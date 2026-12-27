using System.Globalization;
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
using Torvin.Services.Notifications;
using Torvin.Services.Security;
using Torvin.Services.StandingOrders;

namespace Torvin.Services.Services;

public interface ISavingsGoalService
{
    Task<PagedResult<SavingsGoalResponse>> GetMineAsync(SavingsGoalSearchObject search,
        CancellationToken cancellationToken = default);

    Task<SavingsGoalResponse> GetMineByIdAsync(int id, CancellationToken cancellationToken = default);

    Task<SavingsGoalResponse?> GetMineClosestAsync(CancellationToken cancellationToken = default);

    Task<SavingsGoalResponse> CreateAsync(SavingsGoalInsertRequest request, CancellationToken cancellationToken = default);

    Task<SavingsGoalResponse> UpdateAsync(int id, SavingsGoalUpdateRequest request,
        CancellationToken cancellationToken = default);

    Task DeleteAsync(int id, CancellationToken cancellationToken = default);

    Task<SavingsGoalResponse> DepositAsync(int id, SavingsMoveRequest request, CancellationToken cancellationToken = default);

    Task<SavingsGoalResponse> WithdrawAsync(int id, SavingsMoveRequest request, CancellationToken cancellationToken = default);

    Task<PagedResult<SavingsMovementResponse>> GetMovementsAsync(int id, SavingsMovementSearchObject search,
        CancellationToken cancellationToken = default);
}

// Ciljevi štednje prijavljenog korisnika. Uplata skida novac s moje kartice i dodaje ga cilju, a povlačenje obrnuto, u
// valuti cilja. Pokret, oba stanja i audit su jedno snimanje u DB transakciji. Novac ostaje korisnikov, pa to nije
// prenos (Transaction) i budžet ga ne broji. Kad cilj prvi put dostigne iznos, poslije Commit ide SavingsGoalReached,
// a notifikaciju piše Worker
public sealed class SavingsGoalService(
    TorvinDbContext context,
    ICurrentUserService currentUser,
    IMessagePublisher publisher,
    IAuditService audit,
    ILogger<SavingsGoalService> logger) : ISavingsGoalService
{
    public const string NotFound = "Cilj štednje nije pronađen.";
    public const string NameRequired = "Naziv je obavezan.";
    public const string CurrencyMissing = "Odabrana valuta ne postoji.";
    public const string DeadlineInPast = "Rok ne može biti u prošlosti.";
    public const string Conflict = "Cilj je u međuvremenu promijenjen. Osvježite podatke i pokušajte ponovo.";

    public static string WithdrawFirst(string amount) => $"Prvo povucite {amount} s cilja.";

    public static string MoreThanSaved(string amount) => $"Na cilju je {amount}. Više od toga se ne može povući.";

    public async Task<PagedResult<SavingsGoalResponse>> GetMineAsync(SavingsGoalSearchObject search,
        CancellationToken cancellationToken = default)
    {
        var query = Mine(currentUser.UserId);
        if (search.Achieved is { } achieved)
        {
            query = query.Where(g => (g.AchievedAt != null) == achieved);
        }

        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            query = query.Where(g => g.Name.Contains(fts));
        }

        // Rok i procenat zavise od današnjeg datuma, pa se računaju poslije čitanja stranice
        var page = await query.OrderByDescending(g => g.CreatedAt).ThenByDescending(g => g.Id)
            .Select(g => new GoalRow(g.Id, g.Name, g.TargetAmount, g.CurrentAmount, g.CurrencyId, g.Currency.Code,
                g.Deadline, g.AchievedAt, g.CreatedAt))
            .ToPagedResultAsync(search, cancellationToken);
        var today = Today();
        return new PagedResult<SavingsGoalResponse>([.. page.Items.Select(row => ToResponse(row, today))],
            page.TotalCount, page.Page, page.PageSize);
    }

    public async Task<SavingsGoalResponse> GetMineByIdAsync(int id, CancellationToken cancellationToken = default)
    {
        var row = await Mine(currentUser.UserId).Where(g => g.Id == id)
            .Select(g => new GoalRow(g.Id, g.Name, g.TargetAmount, g.CurrentAmount, g.CurrencyId, g.Currency.Code,
                g.Deadline, g.AchievedAt, g.CreatedAt))
            .FirstOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException(NotFound);
        return ToResponse(row, Today());
    }

    // Cilj za karticu "Štednja" na Početnoj: aktivan (nedostignut) cilj koji je najbliži iznosu, a kod istog udjela onaj
    // s ranijim rokom (cilj bez roka na kraju). Bez aktivnog cilja null
    public async Task<SavingsGoalResponse?> GetMineClosestAsync(CancellationToken cancellationToken = default)
    {
        var row = await Mine(currentUser.UserId).Where(g => g.AchievedAt == null)
            .OrderByDescending(g => g.CurrentAmount / g.TargetAmount)
            .ThenBy(g => g.Deadline == null)
            .ThenBy(g => g.Deadline)
            .ThenByDescending(g => g.Id)
            .Select(g => new GoalRow(g.Id, g.Name, g.TargetAmount, g.CurrentAmount, g.CurrencyId, g.Currency.Code,
                g.Deadline, g.AchievedAt, g.CreatedAt))
            .FirstOrDefaultAsync(cancellationToken);
        return row is null ? null : ToResponse(row, Today());
    }

    public async Task<SavingsGoalResponse> CreateAsync(SavingsGoalInsertRequest request,
        CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;

        // Provjere se ponavljaju i ovdje, jer servis mogu zvati i testovi bez validacije modela
        var name = ValidName(request.Name);
        EnsureValidTarget(request.TargetAmount);
        EnsureDeadlineNotPast(request.Deadline);
        await context.EnsureUserActiveAsync(userId, cancellationToken);
        if (!await context.Currencies.AnyAsync(c => c.Id == request.CurrencyId, cancellationToken))
        {
            throw ValidationException.ForField("currencyId", CurrencyMissing);
        }

        var goal = new SavingsGoal
        {
            UserId = userId,
            Name = name,
            TargetAmount = request.TargetAmount,
            CurrencyId = request.CurrencyId,
            Deadline = request.Deadline,
        };
        // Cilj i audit s njegovim ID-em su dva snimanja jedne akcije
        await using (var dbTransaction = await context.Database.BeginTransactionAsync(cancellationToken))
        {
            context.SavingsGoals.Add(goal);
            await context.SaveChangesAsync(cancellationToken);
            audit.Add(AuditActions.SavingsGoalCreated, nameof(SavingsGoal), goal.Id, userId, null,
                new { goal.Name, goal.TargetAmount }, $"Napravljen je cilj štednje „{name}”.");
            await context.SaveChangesAsync(cancellationToken);
            await dbTransaction.CommitAsync(cancellationToken);
        }

        logger.LogInformation("Cilj štednje {SavingsGoalId} napravio korisnik {UserId}.", goal.Id, userId);
        return await GetMineByIdAsync(goal.Id, cancellationToken);
    }

    // Manji ciljani iznos može dostići cilj, pa i izmjena šalje obavijest kad je to prvi put
    public async Task<SavingsGoalResponse> UpdateAsync(int id, SavingsGoalUpdateRequest request,
        CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        var name = ValidName(request.Name);
        EnsureValidTarget(request.TargetAmount);
        await context.EnsureUserActiveAsync(userId, cancellationToken);

        var goal = await LoadOwnAsync(id, userId, cancellationToken);

        // Postojeći rok koji je u međuvremenu prošao smije ostati, a nov rok ne smije biti u prošlosti
        if (request.Deadline != goal.Deadline)
        {
            EnsureDeadlineNotPast(request.Deadline);
        }

        goal.Name = name;
        goal.TargetAmount = request.TargetAmount;
        goal.Deadline = request.Deadline;
        var reached = MarkReachedIfFirstTime(goal);
        await SaveAsync(cancellationToken);

        logger.LogInformation("Cilj štednje {SavingsGoalId} izmijenio korisnik {UserId}.", goal.Id, userId);
        if (reached)
        {
            await PublishReachedAsync(goal, cancellationToken);
        }

        return await GetMineByIdAsync(goal.Id, cancellationToken);
    }

    // Cilj s novcem se ne briše, da novac ne ostane "nigdje". Brisanje je meko, pa pokreti ostaju kao historija
    public async Task DeleteAsync(int id, CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        await context.EnsureUserActiveAsync(userId, cancellationToken);

        var goal = await context.SavingsGoals.Include(g => g.Currency)
            .FirstOrDefaultAsync(g => g.Id == id && g.UserId == userId, cancellationToken)
            ?? throw new NotFoundException(NotFound);
        if (goal.CurrentAmount > 0)
        {
            throw new BusinessException(WithdrawFirst(NotificationTemplates.Amount(goal.CurrentAmount, goal.Currency.Code)));
        }

        context.SavingsGoals.Remove(goal);
        await SaveAsync(cancellationToken);
        logger.LogInformation("Cilj štednje {SavingsGoalId} obrisao korisnik {UserId}.", goal.Id, userId);
    }

    public Task<SavingsGoalResponse> DepositAsync(int id, SavingsMoveRequest request,
        CancellationToken cancellationToken = default) =>
        MoveAsync(id, request, SavingsMovementType.Deposit, cancellationToken);

    public Task<SavingsGoalResponse> WithdrawAsync(int id, SavingsMoveRequest request,
        CancellationToken cancellationToken = default) =>
        MoveAsync(id, request, SavingsMovementType.Withdrawal, cancellationToken);

    public async Task<PagedResult<SavingsMovementResponse>> GetMovementsAsync(int id, SavingsMovementSearchObject search,
        CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        if (!await Mine(userId).AnyAsync(g => g.Id == id, cancellationToken))
        {
            throw new NotFoundException(NotFound);
        }

        var query = context.SavingsMovements.AsNoTracking().Where(m => m.SavingsGoalId == id);
        if (search.Type is not null)
        {
            query = query.Where(m => m.Type == search.Type);
        }

        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            query = query.Where(m => m.Card.Last4Digits.Contains(fts) || (m.Card.Name != null && m.Card.Name.Contains(fts)));
        }

        return await query
            .OrderByDescending(m => m.CreatedAt).ThenByDescending(m => m.Id)
            .Select(m => new SavingsMovementResponse(m.Id, m.Type, m.Amount, m.CardId, m.Card.Name, m.Card.Last4Digits,
                m.CreatedAt))
            .ToPagedResultAsync(search, cancellationToken);
    }

    // Uplata i povlačenje: moja aktivna kartica u valuti cilja. Kartica, cilj, pokret i audit idu u jednom snimanju u
    // DB transakciji. Dva istovremena upisa nad istom karticom ili istim ciljem: drugi dobija konflikt (RowVersion
    // kartice i RowVersion cilja), a ne pogrešan zbir
    private async Task<SavingsGoalResponse> MoveAsync(int id, SavingsMoveRequest request, SavingsMovementType type,
        CancellationToken cancellationToken)
    {
        var userId = currentUser.UserId;
        if (!Money.IsValidAmount(request.Amount))
        {
            throw ValidationException.ForField("amount", Money.InvalidAmount);
        }

        await context.EnsureUserActiveAsync(userId, cancellationToken);

        await using var dbTransaction = await context.Database.BeginTransactionAsync(cancellationToken);

        var goal = await LoadOwnAsync(id, userId, cancellationToken);
        var card = await context.Cards.Include(c => c.CardStatus).Include(c => c.Currency)
            .FirstOrDefaultAsync(c => c.Id == request.CardId && c.UserId == userId, cancellationToken)
            ?? throw ValidationException.ForField("cardId", TransactionService.CardNotFound);
        if (card.CardStatus.Code != CardStatusCodes.Active)
        {
            throw ValidationException.ForField("cardId", TransactionService.CardNotActive(card.Last4Digits));
        }

        if (card.CurrencyId != goal.CurrencyId)
        {
            throw ValidationException.ForField("cardId", TransactionService.CurrencyMismatch(goal.Currency.Code));
        }

        var deposit = type == SavingsMovementType.Deposit;
        if (deposit && card.Balance < request.Amount)
        {
            throw ValidationException.ForField("amount", TransactionService.InsufficientFunds(card.Last4Digits));
        }

        if (!deposit && goal.CurrentAmount < request.Amount)
        {
            throw ValidationException.ForField("amount",
                MoreThanSaved(NotificationTemplates.Amount(goal.CurrentAmount, goal.Currency.Code)));
        }

        var oldValues = Balances(card, goal);
        card.Balance += deposit ? -request.Amount : request.Amount;
        goal.CurrentAmount += deposit ? request.Amount : -request.Amount;
        var reached = MarkReachedIfFirstTime(goal);

        context.SavingsMovements.Add(new SavingsMovement
        {
            SavingsGoalId = goal.Id,
            CardId = card.Id,
            Type = type,
            Amount = request.Amount,
        });
        audit.Add(deposit ? AuditActions.SavingsDeposit : AuditActions.SavingsWithdrawal, nameof(SavingsGoal), goal.Id,
            userId, oldValues, Balances(card, goal), string.Create(CultureInfo.InvariantCulture,
                $"{(deposit ? "Uplata" : "Povlačenje")} {request.Amount:0.00} {goal.Currency.Code}: kartica •••• {card.Last4Digits}, cilj „{goal.Name}“."));

        await SaveAsync(cancellationToken);
        await dbTransaction.CommitAsync(cancellationToken);

        logger.LogInformation("Cilj štednje {SavingsGoalId}: {Type} {Amount}, kartica {CardId}, korisnik {UserId}.",
            goal.Id, type, request.Amount, card.Id, userId);
        if (reached)
        {
            await PublishReachedAsync(goal, cancellationToken);
        }

        return await GetMineByIdAsync(goal.Id, cancellationToken);
    }

    // Dostignut je prvi put kad stanje dođe do cilja. Kasnije povlačenje ne briše AchievedAt, pa nema druge obavijesti
    private static bool MarkReachedIfFirstTime(SavingsGoal goal)
    {
        if (goal.AchievedAt is not null || goal.CurrentAmount < goal.TargetAmount)
        {
            return false;
        }

        goal.AchievedAt = DateTime.UtcNow;
        return true;
    }

    // Stanje je već snimljeno, pa greška reda ne smije korisniku javiti da uplata nije uspjela. Ostaje u logu
    private async Task PublishReachedAsync(SavingsGoal goal, CancellationToken cancellationToken)
    {
        try
        {
            await publisher.PublishAsync(QueueNames.SavingsGoalReached, new SavingsGoalReached(Guid.NewGuid(), goal.Id),
                cancellationToken);
            logger.LogInformation("Cilj štednje {SavingsGoalId} je dostignut.", goal.Id);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            logger.LogError(ex, "Dostignut cilj štednje {SavingsGoalId} nije objavljen na red.", goal.Id);
        }
    }

    private IQueryable<SavingsGoal> Mine(int userId) =>
        context.SavingsGoals.AsNoTracking().Where(g => g.UserId == userId);

    // Tuđi cilj daje isti odgovor kao nepostojeći
    private async Task<SavingsGoal> LoadOwnAsync(int id, int userId, CancellationToken cancellationToken) =>
        await context.SavingsGoals.Include(g => g.Currency)
            .FirstOrDefaultAsync(g => g.Id == id && g.UserId == userId, cancellationToken)
        ?? throw new NotFoundException(NotFound);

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

    private static string ValidName(string? name) =>
        string.IsNullOrWhiteSpace(name) ? throw ValidationException.ForField("name", NameRequired) : name.Trim();

    private static void EnsureValidTarget(decimal target)
    {
        if (!Money.IsValidAmount(target))
        {
            throw ValidationException.ForField("targetAmount", Money.InvalidAmount);
        }
    }

    private static void EnsureDeadlineNotPast(DateOnly? deadline)
    {
        if (deadline < Today())
        {
            throw ValidationException.ForField("deadline", DeadlineInPast);
        }
    }

    // Rok je kalendarski dan korisnika, isto kao termin trajnog naloga
    private static DateOnly Today() => NextRunCalculator.LocalDate(DateTime.UtcNow);

    private static object Balances(Card card, SavingsGoal goal) => new
    {
        CardBalance = card.Balance,
        SavingsAmount = goal.CurrentAmount,
    };

    // Procenat zaokružen nadolje, da 99,99 % ne piše 100 dok cilj nije dostignut
    internal static SavingsGoalResponse ToResponse(GoalRow row, DateOnly today) => new(
        row.Id,
        row.Name,
        row.TargetAmount,
        row.CurrentAmount,
        Math.Max(0, row.TargetAmount - row.CurrentAmount),
        (int)Math.Min(100, Math.Floor(row.CurrentAmount * 100 / row.TargetAmount)),
        row.CurrencyId,
        row.CurrencyCode,
        row.Deadline,
        row.Deadline is { } deadline ? deadline.DayNumber - today.DayNumber : null,
        row.AchievedAt,
        row.CreatedAt);

    internal sealed record GoalRow(int Id, string Name, decimal TargetAmount, decimal CurrentAmount, int CurrencyId,
        string CurrencyCode, DateOnly? Deadline, DateTime? AchievedAt, DateTime CreatedAt);
}
