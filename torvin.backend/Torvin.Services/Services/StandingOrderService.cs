using System.Linq.Expressions;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Model.Messages;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Model.Validation;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Messaging;
using Torvin.Services.Security;
using Torvin.Services.StandingOrders;
using Torvin.Services.StateMachines;

namespace Torvin.Services.Services;

public interface IStandingOrderService
{
    Task<PagedResult<StandingOrderResponse>> GetMineAsync(StandingOrderSearchObject search,
        CancellationToken cancellationToken = default);

    Task<StandingOrderResponse> GetMineByIdAsync(int id, CancellationToken cancellationToken = default);

    Task<StandingOrderResponse> CreateAsync(StandingOrderInsertRequest request, CancellationToken cancellationToken = default);

    Task<StandingOrderResponse> UpdateAsync(int id, StandingOrderUpdateRequest request,
        CancellationToken cancellationToken = default);

    Task<StandingOrderResponse> PauseAsync(int id, CancellationToken cancellationToken = default);

    Task<StandingOrderResponse> ResumeAsync(int id, CancellationToken cancellationToken = default);

    Task<StandingOrderResponse> CancelAsync(int id, CancellationToken cancellationToken = default);

    Task<PagedResult<StandingOrderExecutionResponse>> GetMyExecutionsAsync(int id, StandingOrderExecutionSearchObject search,
        CancellationToken cancellationToken = default);

    Task<PagedResult<StandingOrderResponse>> GetAllAsync(AdminStandingOrderSearchObject search,
        CancellationToken cancellationToken = default);

    Task<StandingOrderResponse> GetByIdAsync(int id, CancellationToken cancellationToken = default);

    Task<PagedResult<StandingOrderExecutionResponse>> GetExecutionsAsync(int id, StandingOrderExecutionSearchObject search,
        CancellationToken cancellationToken = default);

    Task<StandingOrderResponse> CancelByAdminAsync(int id, ReasonRequest request,
        CancellationToken cancellationToken = default);
}

// Trajni nalozi prijavljenog korisnika i admin nadzor (čitanje i otkazivanje uz razlog). API nalog zakazuje i računa sljedeće izvršenje
// (NextRunCalculator), a izvršava ga Worker. Svaki prelaz ide kroz StandingOrderStateMachine i ostavlja audit zapis u
// istom snimanju. Promjena koju napravi vlasnik ne ide na red, jer je niko ne obrađuje. Otkazivanje admina ide, da vlasnik
// dobije obavijest
public sealed class StandingOrderService(
    TorvinDbContext context,
    ICurrentUserService currentUser,
    IMessagePublisher publisher,
    IAuditService audit,
    ILogger<StandingOrderService> logger) : IStandingOrderService
{
    public const int MaxStartDaysAhead = 365;

    public const string NotFound = "Trajni nalog nije pronađen.";
    public const string CannotPaySelf = "Trajni nalog ne može ići na vaš račun.";
    public const string SourceCardNotActive = "Kartica naloga nije aktivna. Odaberite drugu karticu izmjenom naloga.";
    public const string StartDateInPast = "Datum početka ne može biti u prošlosti.";
    public const string StartDateTooFar = "Datum početka može biti najviše godinu dana unaprijed.";
    public const string EndBeforeStart = "Datum kraja ne može biti prije datuma početka.";
    public const string NoRunsLeft = "Nalog u tom periodu nema više nijedno izvršenje.";
    public const string NoRunsLeftOnResume =
        "Nalog nema više izvršenja do datuma kraja. Produžite datum kraja izmjenom naloga ili ga otkažite.";
    public const string StartDateLocked = "Datum početka se ne mijenja kad je nalog već izvršavan.";
    public const string Conflict = "Nalog je u međuvremenu promijenjen. Osvježite podatke i pokušajte ponovo.";

    public Task<PagedResult<StandingOrderResponse>> GetMineAsync(StandingOrderSearchObject search,
        CancellationToken cancellationToken = default) =>
        Newest(Filter(Mine(currentUser.UserId), search, admin: false))
            .Select(ToResponse)
            .ToPagedResultAsync(search, cancellationToken);

    public async Task<StandingOrderResponse> GetMineByIdAsync(int id, CancellationToken cancellationToken = default) =>
        await Mine(currentUser.UserId).Where(o => o.Id == id)
            .Select(ToResponse)
            .FirstOrDefaultAsync(cancellationToken)
        ?? throw new NotFoundException(NotFound);

    public async Task<StandingOrderResponse> CreateAsync(StandingOrderInsertRequest request,
        CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;

        // Provjere se ponavljaju i ovdje, jer servis mogu zvati i testovi bez validacije modela
        EnsureValidAmountAndFrequency(request.Amount, request.Frequency);
        await context.EnsureUserActiveAsync(userId, cancellationToken);
        await EnsureOwnCardAsync(userId, request.SourceCardId, mustBeActive: true, cancellationToken);

        if (request.RecipientUserId == userId)
        {
            throw ValidationException.ForField("recipientUserId", CannotPaySelf);
        }

        // Isto pravilo kao za primaoca prenosa: za nepostojeći, blokiran, admin i nepotvrđen račun poruka je ista
        if (!await context.Users.Where(u => u.Id == request.RecipientUserId).AnyAsync(RecipientService.CanReceiveMoney,
                cancellationToken))
        {
            throw ValidationException.ForField("recipientUserId", TransactionService.RecipientNotFound);
        }

        var endDate = EndDateFor(request.Frequency, request.StartDate, request.EndDate);
        EnsureValidDates(request.StartDate, endDate, checkStart: true);

        // Početak je uvijek prvi termin. Ako je to danas, a 08:00 je prošlo, Worker ga izvrši u sljedećem krugu
        var order = new StandingOrder
        {
            UserId = userId,
            SourceCardId = request.SourceCardId,
            RecipientUserId = request.RecipientUserId,
            Amount = request.Amount,
            Note = Clean(request.Note),
            Frequency = request.Frequency,
            StartDate = request.StartDate,
            EndDate = endDate,
            NextExecutionAt = NextRunCalculator.ToRunUtc(request.StartDate),
        };
        // Nalog i audit s njegovim ID-em su dva snimanja jedne akcije
        await using (var dbTransaction = await context.Database.BeginTransactionAsync(cancellationToken))
        {
            context.StandingOrders.Add(order);
            await context.SaveChangesAsync(cancellationToken);
            audit.Add(AuditActions.StandingOrderCreated, nameof(StandingOrder), order.Id, userId, null,
                new { Status = order.Status.ToString(), order.Amount, Frequency = order.Frequency.ToString(), order.StartDate, order.EndDate },
                "Trajni nalog je zakazan.");
            await context.SaveChangesAsync(cancellationToken);
            await dbTransaction.CommitAsync(cancellationToken);
        }

        logger.LogInformation("Trajni nalog {StandingOrderId}: korisnik {UserId} plaća korisniku {RecipientUserId}, {Frequency} od {StartDate}.",
            order.Id, userId, request.RecipientUserId, request.Frequency, request.StartDate);
        return await GetMineByIdAsync(order.Id, cancellationToken);
    }

    public async Task<StandingOrderResponse> UpdateAsync(int id, StandingOrderUpdateRequest request,
        CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        EnsureValidAmountAndFrequency(request.Amount, request.Frequency);
        await context.EnsureUserActiveAsync(userId, cancellationToken);

        var order = await LoadOwnAsync(id, userId, cancellationToken);
        StandingOrderStateMachine.EnsureCanEdit(order.Status);

        // Pauziran nalog smije zadržati neaktivnu karticu (pauziran je baš zbog nje), a nastavak je provjerava
        await EnsureOwnCardAsync(userId, request.SourceCardId, mustBeActive: order.Status == StandingOrderStatus.Active,
            cancellationToken);

        // Izvršavan nalog ima historiju vezanu za svoj početak, pa se mijenja samo kraj
        var wasExecuted = await context.StandingOrderExecutions.AnyAsync(e => e.StandingOrderId == id, cancellationToken);
        if (wasExecuted && request.StartDate != order.StartDate)
        {
            throw ValidationException.ForField("startDate", StartDateLocked);
        }

        var endDate = EndDateFor(request.Frequency, request.StartDate, request.EndDate);
        EnsureValidDates(request.StartDate, endDate, checkStart: !wasExecuted && request.StartDate != order.StartDate);

        var oldValues = Snapshot(order);
        order.SourceCardId = request.SourceCardId;
        order.Amount = request.Amount;
        order.Note = Clean(request.Note);
        order.Frequency = request.Frequency;
        order.StartDate = request.StartDate;
        order.EndDate = endDate;

        if (order.Status == StandingOrderStatus.Active)
        {
            order.NextExecutionAt = await NextRunAsync(order, cancellationToken)
                ?? throw ValidationException.ForField("endDate", NoRunsLeft);
        }

        audit.Add(AuditActions.StandingOrderUpdated, nameof(StandingOrder), order.Id, userId, oldValues, Snapshot(order),
            "Trajni nalog izmijenjen.");
        await SaveAsync(cancellationToken);

        logger.LogInformation("Trajni nalog {StandingOrderId} izmijenio korisnik {UserId}.", order.Id, userId);
        return await GetMineByIdAsync(order.Id, cancellationToken);
    }

    public Task<StandingOrderResponse> PauseAsync(int id, CancellationToken cancellationToken = default) =>
        ChangeAndSaveAsync(id, StandingOrderStatus.Paused, "Trajni nalog pauziran.", cancellationToken);

    public Task<StandingOrderResponse> ResumeAsync(int id, CancellationToken cancellationToken = default) =>
        ChangeAndSaveAsync(id, StandingOrderStatus.Active, "Trajni nalog nastavljen.", cancellationToken);

    public Task<StandingOrderResponse> CancelAsync(int id, CancellationToken cancellationToken = default) =>
        ChangeAndSaveAsync(id, StandingOrderStatus.Cancelled, "Trajni nalog otkazan.", cancellationToken);

    public async Task<PagedResult<StandingOrderExecutionResponse>> GetMyExecutionsAsync(int id, StandingOrderExecutionSearchObject search,
        CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        if (!await context.StandingOrders.AnyAsync(o => o.Id == id && o.UserId == userId, cancellationToken))
        {
            throw new NotFoundException(NotFound);
        }

        return await ExecutionsPageAsync(id, search, cancellationToken);
    }

    public Task<PagedResult<StandingOrderResponse>> GetAllAsync(AdminStandingOrderSearchObject search,
        CancellationToken cancellationToken = default)
    {
        var query = Filter(context.StandingOrders.AsNoTracking(), search, admin: true);
        if (search.UserId is not null)
        {
            query = query.Where(o => o.UserId == search.UserId);
        }

        return Newest(query).Select(ToResponse).ToPagedResultAsync(search, cancellationToken);
    }

    public async Task<StandingOrderResponse> GetByIdAsync(int id, CancellationToken cancellationToken = default) =>
        await context.StandingOrders.AsNoTracking().Where(o => o.Id == id)
            .Select(ToResponse)
            .FirstOrDefaultAsync(cancellationToken)
        ?? throw new NotFoundException(NotFound);

    public async Task<PagedResult<StandingOrderExecutionResponse>> GetExecutionsAsync(int id, StandingOrderExecutionSearchObject search,
        CancellationToken cancellationToken = default)
    {
        if (!await context.StandingOrders.AnyAsync(o => o.Id == id, cancellationToken))
        {
            throw new NotFoundException(NotFound);
        }

        return await ExecutionsPageAsync(id, search, cancellationToken);
    }

    // Admin zaustavlja tuđi nalog uz razlog koji vidi vlasnik. Račun vlasnika se ne provjerava, jer se otkazuje i nalog
    // blokiranog korisnika
    public async Task<StandingOrderResponse> CancelByAdminAsync(int id, ReasonRequest request,
        CancellationToken cancellationToken = default)
    {
        var reason = (request.Reason ?? "").Trim();
        if (reason.Length is < ReasonRequest.ReasonMinLength or > ReasonRequest.ReasonMaxLength)
        {
            throw ValidationException.ForField("reason", ReasonRequest.ReasonLengthMessage);
        }

        var order = await context.StandingOrders.FirstOrDefaultAsync(o => o.Id == id, cancellationToken)
            ?? throw new NotFoundException(NotFound);
        var oldStatus = order.Status;
        StandingOrderStateMachine.EnsureCanChange(oldStatus, StandingOrderStatus.Cancelled);

        order.Status = StandingOrderStatus.Cancelled;
        order.NextExecutionAt = null;
        order.CancellationReason = reason;
        audit.Add(AuditActions.StandingOrderStatusChanged, nameof(StandingOrder), order.Id, currentUser.UserId,
            new { Status = oldStatus.ToString() }, new { Status = order.Status.ToString(), CancellationReason = reason },
            $"Administrator je otkazao trajni nalog. Razlog: {reason}");
        await SaveAsync(cancellationToken);

        logger.LogInformation("Trajni nalog {StandingOrderId}: {OldStatus} → {NewStatus}, otkazao administrator {AdminUserId}.",
            order.Id, oldStatus, order.Status, currentUser.UserId);
        await PublishCancelledAsync(order.Id, cancellationToken);
        return await GetByIdAsync(order.Id, cancellationToken);
    }

    // Otkazivanje je već snimljeno, pa greška reda ne smije javiti da nije uspjelo. Ostaje u logu
    private async Task PublishCancelledAsync(int orderId, CancellationToken cancellationToken)
    {
        try
        {
            await publisher.PublishAsync(QueueNames.StandingOrderCancelled, new StandingOrderCancelled(Guid.NewGuid(), orderId),
                cancellationToken);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            logger.LogError(ex, "Otkazan trajni nalog {StandingOrderId} nije objavljen na red.", orderId);
        }
    }

    private async Task<StandingOrderResponse> ChangeAndSaveAsync(int id, StandingOrderStatus toStatus, string description,
        CancellationToken cancellationToken)
    {
        var userId = currentUser.UserId;
        await context.EnsureUserActiveAsync(userId, cancellationToken);

        var order = await LoadOwnAsync(id, userId, cancellationToken);
        var oldStatus = order.Status;
        StandingOrderStateMachine.EnsureCanChange(oldStatus, toStatus);

        if (toStatus == StandingOrderStatus.Active)
        {
            // Nastavak ponovo troši karticu, pa ona mora biti aktivna. Propušteni termini iz pauze se ne nadoknađuju
            if (!await context.Cards.AnyAsync(c => c.Id == order.SourceCardId && c.CardStatus.Code == CardStatusCodes.Active,
                    cancellationToken))
            {
                throw new BusinessException(SourceCardNotActive);
            }

            order.NextExecutionAt = await NextRunAsync(order, cancellationToken)
                ?? throw new BusinessException(NoRunsLeftOnResume);
        }
        else
        {
            order.NextExecutionAt = null;
        }

        order.Status = toStatus;
        audit.Add(AuditActions.StandingOrderStatusChanged, nameof(StandingOrder), order.Id, userId,
            new { Status = oldStatus.ToString() }, new { Status = toStatus.ToString() }, description);
        await SaveAsync(cancellationToken);

        logger.LogInformation("Trajni nalog {StandingOrderId}: {OldStatus} → {NewStatus}, promijenio korisnik {UserId}.",
            order.Id, oldStatus, toStatus, userId);
        return await GetMineByIdAsync(order.Id, cancellationToken);
    }

    // Sljedeći termin od danas, ali nikad termin koji je već uspješno izvršen (nastavak ili izmjena istog dana).
    // Termin s neuspjelim pokušajima nije izvršen, pa ga Worker ponovo pokušava
    private async Task<DateTime?> NextRunAsync(StandingOrder order, CancellationToken cancellationToken)
    {
        var fromDate = NextRunCalculator.LocalDate(DateTime.UtcNow);
        var lastDone = await context.StandingOrderExecutions
            .Where(e => e.StandingOrderId == order.Id && e.Status == StandingOrderExecutionStatus.Succeeded)
            .MaxAsync(e => (DateTime?)e.ScheduledFor, cancellationToken);
        if (lastDone is not null && NextRunCalculator.LocalDate(lastDone.Value) >= fromDate)
        {
            fromDate = NextRunCalculator.LocalDate(lastDone.Value).AddDays(1);
        }

        return NextRunCalculator.NextRunUtc(order.Frequency, order.StartDate, order.EndDate, fromDate);
    }

    // Tuđi nalog daje isti odgovor kao nepostojeći, da se ne otkrije da postoji
    private async Task<StandingOrder> LoadOwnAsync(int id, int userId, CancellationToken cancellationToken) =>
        await context.StandingOrders.FirstOrDefaultAsync(o => o.Id == id && o.UserId == userId, cancellationToken)
        ?? throw new NotFoundException(NotFound);

    // Tuđa i nepostojeća kartica daju istu poruku
    private async Task EnsureOwnCardAsync(int userId, int cardId, bool mustBeActive, CancellationToken cancellationToken)
    {
        var statusCode = await context.Cards
            .Where(c => c.Id == cardId && c.UserId == userId)
            .Select(c => c.CardStatus.Code)
            .FirstOrDefaultAsync(cancellationToken)
            ?? throw ValidationException.ForField("sourceCardId", CardService.NotFound);

        if (mustBeActive && statusCode != CardStatusCodes.Active)
        {
            throw ValidationException.ForField("sourceCardId", SourceCardNotActive);
        }
    }

    private static void EnsureValidAmountAndFrequency(decimal amount, StandingOrderFrequency frequency)
    {
        if (!Money.IsValidAmount(amount))
        {
            throw ValidationException.ForField("amount", Money.InvalidAmount);
        }

        if (!Enum.IsDefined(frequency))
        {
            throw ValidationException.ForField("frequency", StandingOrderInsertRequest.FrequencyMessage);
        }
    }

    // Datumi su lokalni kalendarski dani, pa se i "danas" uzima po lokalnom kalendaru
    private static void EnsureValidDates(DateOnly startDate, DateOnly? endDate, bool checkStart)
    {
        if (checkStart)
        {
            var today = NextRunCalculator.LocalDate(DateTime.UtcNow);
            if (startDate < today)
            {
                throw ValidationException.ForField("startDate", StartDateInPast);
            }

            if (startDate > today.AddDays(MaxStartDaysAhead))
            {
                throw ValidationException.ForField("startDate", StartDateTooFar);
            }
        }

        if (endDate < startDate)
        {
            throw ValidationException.ForField("endDate", EndBeforeStart);
        }
    }

    // Jednokratni nalog ima jedan termin, pa mu je kraj isti dan kao početak
    private static DateOnly? EndDateFor(StandingOrderFrequency frequency, DateOnly startDate, DateOnly? endDate) =>
        frequency == StandingOrderFrequency.Once ? startDate : endDate;

    private static string? Clean(string? note) => string.IsNullOrWhiteSpace(note) ? null : note.Trim();

    private static object Snapshot(StandingOrder order) => new
    {
        order.SourceCardId,
        order.Amount,
        Frequency = order.Frequency.ToString(),
        order.StartDate,
        order.EndDate,
        order.Note,
    };

    // Status i termin su concurrency tokeni: upis koji ih je pročitao prije nego što ih je drugi zahtjev ili Worker
    // promijenio ne uspijeva. Dvije izmjene koje ne mijenjaju ni status ni termin prolaze, i zadnja pobjeđuje
    private async Task SaveAsync(CancellationToken cancellationToken)
    {
        try
        {
            await context.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateException)
        {
            throw new BusinessException(Conflict);
        }
    }

    private Task<PagedResult<StandingOrderExecutionResponse>> ExecutionsPageAsync(int id, StandingOrderExecutionSearchObject search,
        CancellationToken cancellationToken)
    {
        var query = context.StandingOrderExecutions.AsNoTracking().Where(e => e.StandingOrderId == id);
        if (search.Status is not null)
        {
            query = query.Where(e => e.Status == search.Status);
        }

        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            query = query.Where(e => e.FailureReason != null && e.FailureReason.Contains(fts));
        }

        return query
            .OrderByDescending(e => e.ScheduledFor)
            .ThenByDescending(e => e.AttemptNumber)
            .ThenByDescending(e => e.Id)
            .Select(e => new StandingOrderExecutionResponse(e.Id, e.ScheduledFor, e.AttemptNumber, e.Status,
                e.FailureReason, e.TransactionId, e.CreatedAt))
            .ToPagedResultAsync(search, cancellationToken);
    }

    private IQueryable<StandingOrder> Mine(int userId) =>
        context.StandingOrders.AsNoTracking().Where(o => o.UserId == userId);

    private static IOrderedQueryable<StandingOrder> Newest(IQueryable<StandingOrder> query) =>
        query.OrderByDescending(o => o.CreatedAt).ThenByDescending(o => o.Id);

    // Fts traži po primaocu i napomeni, a admin i po vlasniku naloga
    private static IQueryable<StandingOrder> Filter(IQueryable<StandingOrder> query, StandingOrderSearchObject search,
        bool admin)
    {
        if (search.Status is not null)
        {
            query = query.Where(o => o.Status == search.Status);
        }

        if (search.Frequency is not null)
        {
            query = query.Where(o => o.Frequency == search.Frequency);
        }

        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            query = query.Where(o => (o.Note != null && o.Note.Contains(fts))
                || (o.RecipientUser.FirstName + " " + o.RecipientUser.LastName).Contains(fts)
                || o.RecipientUser.Username.Contains(fts)
                || (admin && ((o.User.FirstName + " " + o.User.LastName).Contains(fts)
                    || o.User.Username.Contains(fts))));
        }

        return query;
    }

    private static readonly Expression<Func<StandingOrder, StandingOrderResponse>> ToResponse = o => new StandingOrderResponse(
        o.Id,
        o.UserId,
        o.User.FirstName,
        o.User.LastName,
        o.User.PhotoKey,
        o.SourceCardId,
        o.SourceCard.Name,
        o.SourceCard.Last4Digits,
        o.SourceCard.Currency.Code,
        o.SourceCard.CardStatus.Code == CardStatusCodes.Active,
        o.RecipientUserId,
        o.RecipientUser.FirstName,
        o.RecipientUser.LastName,
        o.RecipientUser.PhotoKey,
        o.Amount,
        o.Note,
        o.Frequency,
        o.StartDate,
        o.EndDate,
        o.NextExecutionAt,
        o.Status,
        o.CancellationReason,
        o.CreatedAt);
}
