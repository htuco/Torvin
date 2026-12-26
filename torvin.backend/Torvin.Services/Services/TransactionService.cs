using System.Globalization;
using System.Linq.Expressions;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Storage;
using Microsoft.Extensions.Logging;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Model.Messages;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Model.Validation;
using Torvin.Services.Budgets;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Messaging;
using Torvin.Services.Notifications;
using Torvin.Services.Security;
using Torvin.Services.StandingOrders;
using Torvin.Services.StateMachines;

namespace Torvin.Services.Services;

public interface ITransactionService
{
    Task<TransactionResponse> CreateAsync(TransactionInsertRequest request, CancellationToken cancellationToken = default);

    Task<TransactionResponse> MoveBalanceAsync(int fromCardId, CardBalanceMoveRequest request,
        CancellationToken cancellationToken = default);

    Task<PagedResult<TransactionResponse>> GetMineAsync(TransactionSearchObject search,
        CancellationToken cancellationToken = default);

    Task<TransactionResponse> GetMineByIdAsync(int id, CancellationToken cancellationToken = default);

    Task<PagedResult<CardMovementResponse>> GetCardMovementsAsync(int cardId, BaseSearchObject search,
        CancellationToken cancellationToken = default);

    Task<TransactionResponse> PayMoneyRequestAsync(int moneyRequestId, MoneyRequestPayRequest request,
        CancellationToken cancellationToken = default);

    Task<ReversalRequestDetailResponse> ApproveReversalAsync(int reversalRequestId,
        CancellationToken cancellationToken = default);

    Task<StandingOrderExecutionStatus?> ExecuteStandingOrderAsync(StandingOrderDue message,
        CancellationToken cancellationToken = default);

    Task<AdminTransactionResponse> TopUpAsync(int cardId, CardTopUpRequest request,
        CancellationToken cancellationToken = default);

    Task<TransactionResponse> SetCategoryAsync(int id, TransactionCategoryAssignRequest request,
        CancellationToken cancellationToken = default);

    Task<PagedResult<AdminTransactionResponse>> GetAllAsync(AdminTransactionSearchObject search,
        CancellationToken cancellationToken = default);

    Task<AdminTransactionResponse> GetByIdAsync(int id, CancellationToken cancellationToken = default);
}

// Interni prenos s kartice prijavljenog korisnika na karticu drugog korisnika, prenos između svojih kartica (s izgubljene
// ili ukradene cijeli balans), plaćanje prihvaćenog zahtjeva za novac, povrat odobrenog poništenja, izvršenje trajnog naloga (Worker) i historija iz pogleda učesnika. Prenos je u valuti kartice pošiljaoca, a primalac
// mora imati aktivnu karticu u istoj valuti
public sealed class TransactionService(
    TorvinDbContext context,
    ICurrentUserService currentUser,
    IMessagePublisher publisher,
    IAuditService audit,
    ILogger<TransactionService> logger) : ITransactionService
{
    public const string CardNotFound = "Kartica nije pronađena.";
    public const string CannotSendToSelf = "Ne možete poslati novac sebi.";
    public const string RecipientNotFound = "Primalac nije pronađen.";
    public const string CategoryMissing = "Odabrana kategorija ne postoji.";
    public const string NotFound = "Transakcija nije pronađena.";
    public const string DateRangeInvalid = "Datum do ne može biti prije datuma od.";
    public const string AmountRangeInvalid = "Iznos do ne može biti manji od iznosa od.";
    public const string WholeBalanceOnly = "S izgubljene, ukradene ili istekle kartice prebacuje se cijeli balans, bez iznosa.";
    public const string NothingToMove = "Na kartici nema novca za prebacivanje.";
    public const string TopUpOwnerBlocked = "Račun vlasnika kartice je blokiran, pa se sredstva ne mogu dodati.";
    public const string SameCard = "Odaberite drugu karticu.";

    public static string CardNotActive(string last4) => $"Kartica •••• {last4} nije aktivna.";

    public static string RecipientHasNoCard(string currencyCode) => $"Primalac nema aktivnu karticu u valuti {currencyCode}.";

    public static string InsufficientFunds(string last4) => $"Nedovoljno sredstava na kartici •••• {last4}.";

    public static string CurrencyMismatch(string currencyCode) => $"Odaberite aktivnu karticu u valuti {currencyCode}.";

    public static string RequesterCannotReceive(string currencyCode) =>
        $"Podnosilac zahtjeva trenutno ne može primiti novac u valuti {currencyCode}.";

    public const string CategoryOnlySender = "Kategoriju transakcije dodjeljuje samo pošiljalac.";
    public const string CategoryOnlyForPayments = "Kategorija se dodjeljuje samo plaćanjima drugom korisniku.";

    public const string ReversalCardMissing = "Kartica transakcije više ne postoji, pa povrat nije moguć.";

    public static string ReversalCardClosed(string last4) => $"Kartica •••• {last4} je zatvorena, pa povrat nije moguć.";

    public static string ReceiverInsufficientFunds(string last4) =>
        $"Primalac nema dovoljno sredstava na kartici •••• {last4} za povrat.";

    public async Task<TransactionResponse> CreateAsync(TransactionInsertRequest request,
        CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;

        // Provjere se ponavljaju i ovdje, jer servis mogu zvati i testovi i drugi servisi bez validacije modela
        if (!Money.IsValidAmount(request.Amount))
        {
            throw ValidationException.ForField("amount", Money.InvalidAmount);
        }

        await context.EnsureUserActiveAsync(userId, cancellationToken);

        // Dva snimanja (prenos, pa audit s Id-em transakcije) su jedna cjelina. Bez Commit se oba vraćaju
        await using var dbTransaction = await context.Database.BeginTransactionAsync(cancellationToken);

        var fromCard = await context.Cards.Include(c => c.CardStatus).Include(c => c.Currency)
            .FirstOrDefaultAsync(c => c.Id == request.FromCardId && c.UserId == userId, cancellationToken)
            ?? throw ValidationException.ForField("fromCardId", CardNotFound);
        if (fromCard.CardStatus.Code != CardStatusCodes.Active)
        {
            throw ValidationException.ForField("fromCardId", CardNotActive(fromCard.Last4Digits));
        }

        var toCard = await FindRecipientCardAsync(userId, request.ToUserId, fromCard, cancellationToken);

        if (request.TransactionCategoryId is not null
            && !await context.TransactionCategories.AnyAsync(c => c.Id == request.TransactionCategoryId, cancellationToken))
        {
            throw ValidationException.ForField("transactionCategoryId", CategoryMissing);
        }

        if (fromCard.Balance < request.Amount)
        {
            throw ValidationException.ForField("amount", InsufficientFunds(fromCard.Last4Digits));
        }

        var transaction = await NewTransactionAsync(fromCard, toCard, request.Amount, TransactionTypeCodes.Transfer,
            cancellationToken);
        transaction.TransactionCategoryId = request.TransactionCategoryId;
        transaction.Note = string.IsNullOrWhiteSpace(request.Note) ? null : request.Note.Trim();

        return await PostAsync(dbTransaction, transaction, fromCard, toCard, string.Create(CultureInfo.InvariantCulture,
            $"Prenos {request.Amount:0.00} {fromCard.Currency.Code} s kartice •••• {fromCard.Last4Digits} na karticu •••• {toCard.Last4Digits}."),
            CardService.Conflict, cancellationToken);
    }

    // Prenos na moju drugu aktivnu karticu iste valute: s aktivne iznos po izboru, a s izgubljene ili ukradene cijeli
    // balans. Prijavljena kartica ostaje u svom statusu s balansom 0, pa je admin može zatvoriti
    public async Task<TransactionResponse> MoveBalanceAsync(int fromCardId, CardBalanceMoveRequest request,
        CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        await context.EnsureUserActiveAsync(userId, cancellationToken);

        await using var dbTransaction = await context.Database.BeginTransactionAsync(cancellationToken);

        // Izvorna kartica je u ruti, pa tuđa daje 404 kao i ostale akcije kartice
        var fromCard = await OwnCardAsync(userId, fromCardId, cancellationToken)
            ?? throw new NotFoundException(CardService.NotFound);
        CardStateMachine.EnsureCanMoveBalance(fromCard.CardStatus.Code);
        var amount = AmountToMove(fromCard, request.Amount);
        if (request.ToCardId == fromCard.Id)
        {
            throw ValidationException.ForField("toCardId", SameCard);
        }

        var toCard = await OwnCardAsync(userId, request.ToCardId, cancellationToken)
            ?? throw ValidationException.ForField("toCardId", CardNotFound);
        if (toCard.CardStatus.Code != CardStatusCodes.Active)
        {
            throw ValidationException.ForField("toCardId", CardNotActive(toCard.Last4Digits));
        }

        if (toCard.CurrencyId != fromCard.CurrencyId)
        {
            throw ValidationException.ForField("toCardId", CurrencyMismatch(fromCard.Currency.Code));
        }

        var transaction = await NewTransactionAsync(fromCard, toCard, amount, TransactionTypeCodes.OwnCardTransfer,
            cancellationToken);
        return await PostAsync(dbTransaction, transaction, fromCard, toCard, string.Create(CultureInfo.InvariantCulture,
            $"Prebacivanje {amount:0.00} {fromCard.Currency.Code} s kartice •••• {fromCard.Last4Digits} ({fromCard.CardStatus.Name}) na karticu •••• {toCard.Last4Digits}."),
            CardService.Conflict, cancellationToken);
    }

    // Platilac plaća prihvaćen zahtjev sa svoje kartice u valuti zahtjeva, a novac ide na karticu podnosioca koju bira
    // server (isto pravilo kao kod prenosa). Prenos, prelaz u Paid, veza na transakciju i audit su jedna DB transakcija:
    // ako bilo šta ne prođe (npr. nedovoljno sredstava), zahtjev ostaje prihvaćen
    public async Task<TransactionResponse> PayMoneyRequestAsync(int moneyRequestId, MoneyRequestPayRequest request,
        CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        await context.EnsureUserActiveAsync(userId, cancellationToken);

        await using var dbTransaction = await context.Database.BeginTransactionAsync(cancellationToken);

        // Tuđi zahtjev daje isti odgovor kao nepostojeći
        var moneyRequest = await context.MoneyRequests.Include(r => r.Currency)
            .FirstOrDefaultAsync(r => r.Id == moneyRequestId && (r.RequesterUserId == userId || r.PayerUserId == userId),
                cancellationToken)
            ?? throw new NotFoundException(MoneyRequestService.NotFound);
        MoneyRequestStateMachine.EnsureCanChange(moneyRequest.Status, MoneyRequestStatus.Paid,
            MoneyRequestService.ActorOf(moneyRequest, userId));

        var fromCard = await OwnCardAsync(userId, request.FromCardId, cancellationToken)
            ?? throw ValidationException.ForField("fromCardId", CardNotFound);
        if (fromCard.CardStatus.Code != CardStatusCodes.Active)
        {
            throw ValidationException.ForField("fromCardId", CardNotActive(fromCard.Last4Digits));
        }

        if (fromCard.CurrencyId != moneyRequest.CurrencyId)
        {
            throw ValidationException.ForField("fromCardId", CurrencyMismatch(moneyRequest.Currency.Code));
        }

        if (fromCard.Balance < moneyRequest.Amount)
        {
            throw ValidationException.ForField("fromCardId", InsufficientFunds(fromCard.Last4Digits));
        }

        // Podnosilac nije polje forme, pa je greška poruka. Ista je za blokiran račun i za karticu koje više nema
        var requesterCannotReceive = new BusinessException(RequesterCannotReceive(moneyRequest.Currency.Code));
        if (!await CanReceiveAsync(moneyRequest.RequesterUserId, cancellationToken))
        {
            throw requesterCannotReceive;
        }

        var toCard = await ActiveCardInCurrencyAsync(moneyRequest.RequesterUserId, moneyRequest.CurrencyId, cancellationToken)
            ?? throw requesterCannotReceive;

        var transaction = await NewTransactionAsync(fromCard, toCard, moneyRequest.Amount, TransactionTypeCodes.MoneyRequest,
            cancellationToken);
        transaction.Note = moneyRequest.Note;

        // Zahtjev se snima u istom snimanju kao prenos, pa EF upiše i TransactionId nove transakcije
        moneyRequest.Status = MoneyRequestStatus.Paid;
        moneyRequest.Transaction = transaction;
        audit.Add(AuditActions.MoneyRequestStatusChanged, nameof(MoneyRequest), moneyRequest.Id, userId,
            new { Status = MoneyRequestStatus.Accepted.ToString() }, new { Status = MoneyRequestStatus.Paid.ToString() },
            string.Create(CultureInfo.InvariantCulture,
                $"Plaćen zahtjev za novac: {moneyRequest.Amount:0.00} {fromCard.Currency.Code} s kartice •••• {fromCard.Last4Digits}."));

        return await PostAsync(dbTransaction, transaction, fromCard, toCard, string.Create(CultureInfo.InvariantCulture,
            $"Plaćanje zahtjeva za novac: {moneyRequest.Amount:0.00} {fromCard.Currency.Code} s kartice •••• {fromCard.Last4Digits} na karticu •••• {toCard.Last4Digits}."),
            MoneyRequestService.Conflict, cancellationToken);
    }

    // Admin odobrava zahtjev za poništenje: korektivna transakcija vraća iznos s kartice primaoca na karticu
    // pošiljaoca originala, original prelazi u Reversed, a zahtjev u Approved. Sve je jedna DB transakcija: ako primalac
    // nema dovoljno sredstava ili je kartica zatvorena, ništa se ne mijenja i zahtjev čeka dalje. Korekcija ne objavljuje
    // TransactionCompleted, da ne bude "primljena uplata" uz obavijest o poništenju i da je budžet ne broji kao trošak.
    // Obje strane obavještava ReversalDecided poslije Commit
    public async Task<ReversalRequestDetailResponse> ApproveReversalAsync(int reversalRequestId,
        CancellationToken cancellationToken = default)
    {
        var adminId = currentUser.UserId;

        await using var dbTransaction = await context.Database.BeginTransactionAsync(cancellationToken);

        var reversal = await context.ReversalRequests.Include(r => r.Transaction).ThenInclude(t => t.TransactionStatus)
            .FirstOrDefaultAsync(r => r.Id == reversalRequestId, cancellationToken)
            ?? throw new NotFoundException(ReversalRequestService.NotFound);
        ReversalRequestStateMachine.EnsureCanChange(reversal.Status, ReversalRequestStatus.Approved, ReversalActor.Admin);

        // Provjereno i pri podnošenju, ali se ovdje vraća novac, pa se ne oslanja na stanje od prije nekoliko dana
        var original = reversal.Transaction;
        if (original.TransactionStatus.Code != TransactionStatusCodes.Completed)
        {
            throw new BusinessException(ReversalRequestService.NotReversible);
        }

        var fromCard = await ReversalCardAsync(original.ReceiverCardId, cancellationToken);
        var toCard = await ReversalCardAsync(original.SenderCardId, cancellationToken);
        if (fromCard.Balance < original.Amount)
        {
            throw new BusinessException(ReceiverInsufficientFunds(fromCard.Last4Digits));
        }

        var correction = await NewTransactionAsync(fromCard, toCard, original.Amount, TransactionTypeCodes.Correction,
            cancellationToken);
        correction.OriginalTransactionId = original.Id;
        correction.Note = $"Povrat za {original.ReferenceNumber}";

        // Original, zahtjev i audit prelaza se snimaju u prvom snimanju knjiženja, zajedno s korekcijom
        original.TransactionStatus = await context.TransactionStatuses
            .SingleAsync(s => s.Code == TransactionStatusCodes.Reversed, cancellationToken);
        reversal.Status = ReversalRequestStatus.Approved;
        reversal.DecidedByUserId = adminId;
        reversal.DecidedAt = DateTime.UtcNow;
        reversal.CorrectiveTransaction = correction;
        var description = string.Create(CultureInfo.InvariantCulture,
            $"Odobreno poništenje transakcije {original.ReferenceNumber}: {original.Amount:0.00} {fromCard.Currency.Code} vraćeno s kartice •••• {fromCard.Last4Digits} na karticu •••• {toCard.Last4Digits}.");
        audit.Add(AuditActions.ReversalApproved, nameof(ReversalRequest), reversal.Id, adminId,
            new { Status = ReversalRequestStatus.Pending.ToString() }, new { Status = reversal.Status.ToString() },
            description);

        await BookAsync(correction, fromCard, toCard, adminId, description, ReversalRequestService.Conflict,
            cancellationToken);
        await dbTransaction.CommitAsync(cancellationToken);

        logger.LogInformation("Zahtjev za poništenje {ReversalRequestId} odobrio administrator {AdminUserId}: korektivna transakcija {TransactionId}.",
            reversal.Id, adminId, correction.Id);
        await ReversalDecisionMessages.PublishAsync(context, publisher, logger, reversal.Id, cancellationToken);
        return await ReversalRequestService.GetDetailAsync(context, reversal.Id, cancellationToken)
            ?? throw new NotFoundException(ReversalRequestService.NotFound);
    }

    // Worker izvršava dospio trajni nalog. Sve je jedna DB transakcija: preuzimanje naloga, zapis pokušaja, prenos ako
    // može, sljedeći termin ili kraj naloga, audit i notifikacija vlasniku. Vraća ishod, a null kad nalog nije preuzet
    // (termin je već obrađen, ili je nalog pauziran, otkazan ili izmijenjen). Prijavljenog korisnika ovdje nema, pa se
    // ne čita: akter knjiženja je vlasnik naloga, a prelaza u Completed ili Failed sistem
    public async Task<StandingOrderExecutionStatus?> ExecuteStandingOrderAsync(StandingOrderDue message,
        CancellationToken cancellationToken = default)
    {
        await using var dbTransaction = await context.Database.BeginTransactionAsync(cancellationToken);

        // Samo jedan izvršilac nađe nalog aktivan i s ovim terminom. SQL Server drži red zaključan do Commit, pa drugi
        // Worker ili duplikat poruke čeka, a onda ne nađe ništa. Bez Commit se preuzimanje vraća
        var now = DateTime.UtcNow;
        var claimed = await context.StandingOrders
            .Where(o => o.Id == message.StandingOrderId && o.Status == StandingOrderStatus.Active
                && o.NextExecutionAt == message.DueAt && o.NextExecutionAt <= now)
            .ExecuteUpdateAsync(setters => setters.SetProperty(o => o.NextExecutionAt, (DateTime?)null), cancellationToken);
        if (claimed == 0)
        {
            logger.LogInformation("Trajni nalog {StandingOrderId}: termin {DueAt:O} je već obrađen ili nalog nije aktivan, poruka {MessageId} se preskače.",
                message.StandingOrderId, message.DueAt, message.MessageId);
            return null;
        }

        var order = await context.StandingOrders
            .Include(o => o.SourceCard).ThenInclude(c => c.CardStatus)
            .Include(o => o.SourceCard).ThenInclude(c => c.Currency)
            .SingleAsync(o => o.Id == message.StandingOrderId, cancellationToken);
        var fromCard = order.SourceCard;
        var recipientName = await context.Users.Where(u => u.Id == order.RecipientUserId)
            .Select(u => u.FirstName + " " + u.LastName)
            .SingleAsync(cancellationToken);
        var amount = NotificationTemplates.Amount(order.Amount, fromCard.Currency.Code);

        var execution = await NewExecutionAsync(order, message.DueAt, cancellationToken);
        context.StandingOrderExecutions.Add(execution);

        var toCard = await ActiveCardInCurrencyAsync(order.RecipientUserId, fromCard.CurrencyId, cancellationToken);
        var failure = await StandingOrderFailureAsync(order, toCard, cancellationToken);
        if (failure is not null)
        {
            execution.Status = StandingOrderExecutionStatus.Failed;
            execution.FailureReason = failure;

            // Pravilo iz 23: isti termin najviše tri puta, sat jedan poslije drugog, pa nalog prelazi u Failed
            var stopped = execution.AttemptNumber >= StandingOrderStateMachine.MaxAttemptsPerRun;
            if (stopped)
            {
                ChangeStandingOrderStatus(order, StandingOrderStatus.Failed,
                    $"Trajni nalog zaustavljen poslije {execution.AttemptNumber} neuspjela pokušaja termina. {failure}");
            }
            else
            {
                order.NextExecutionAt = now + StandingOrderStateMachine.RetryDelay;
            }

            context.Notifications.Add(NotificationTemplates.StandingOrderFailed(order.UserId, order.Id, amount, failure,
                recipientName, stopped).ToNotification(message.MessageId));
            await SaveAsync(StandingOrderService.Conflict, cancellationToken);
            await dbTransaction.CommitAsync(cancellationToken);

            logger.LogWarning("Trajni nalog {StandingOrderId}: termin {ScheduledFor:O}, pokušaj {AttemptNumber} nije uspio ({Reason}). Nalog zaustavljen: {Stopped}.",
                order.Id, execution.ScheduledFor, execution.AttemptNumber, failure, stopped);
            return StandingOrderExecutionStatus.Failed;
        }

        var transaction = await NewTransactionAsync(fromCard, toCard!, order.Amount, TransactionTypeCodes.StandingOrder,
            cancellationToken);
        transaction.Note = order.Note;
        execution.Status = StandingOrderExecutionStatus.Succeeded;
        execution.Transaction = transaction;

        order.NextExecutionAt = NextRunCalculator.NextRunAfterExecutionUtc(order.Frequency, order.StartDate,
            order.EndDate, execution.ScheduledFor, now);
        var lastTerm = order.NextExecutionAt is null;
        if (lastTerm)
        {
            ChangeStandingOrderStatus(order, StandingOrderStatus.Completed, "Trajni nalog završen: izvršen zadnji termin.");
        }

        context.Notifications.Add(NotificationTemplates.StandingOrderExecuted(order.UserId, order.Id, amount,
            fromCard.Last4Digits, recipientName, lastTerm).ToNotification(message.MessageId));

        // Nalog, pokušaj, prelaz i notifikacija se snimaju u prvom snimanju knjiženja, zajedno s transakcijom
        await BookAsync(transaction, fromCard, toCard!, order.UserId, string.Create(CultureInfo.InvariantCulture,
            $"Trajni nalog: {order.Amount:0.00} {fromCard.Currency.Code} s kartice •••• {fromCard.Last4Digits} na karticu •••• {toCard!.Last4Digits}."),
            StandingOrderService.Conflict, cancellationToken);
        await dbTransaction.CommitAsync(cancellationToken);

        logger.LogInformation("Trajni nalog {StandingOrderId}: termin {ScheduledFor:O}, pokušaj {AttemptNumber} izvršen, transakcija {TransactionId}.",
            order.Id, execution.ScheduledFor, execution.AttemptNumber, transaction.Id);
        await PublishCompletedAsync(transaction, fromCard.Currency.Code, cancellationToken);
        return StandingOrderExecutionStatus.Succeeded;
    }

    // Admin dodaje novac na aktivnu karticu. Kartice pošiljaoca nema, pa ne ide kroz BookAsync, ali pravila su ista:
    // balans, transakcija i audit su jedna DB transakcija, a događaj ide poslije Commit. Blokada računa blokira i kartice,
    // ali ih admin može deblokirati prije računa, pa se vlasnik provjerava posebno
    public async Task<AdminTransactionResponse> TopUpAsync(int cardId, CardTopUpRequest request,
        CancellationToken cancellationToken = default)
    {
        if (!Money.IsValidAmount(request.Amount))
        {
            throw ValidationException.ForField("amount", Money.InvalidAmount);
        }

        // Dužina se provjerava i poslije Trim, da razmaci ne prođu kao razlog
        var reason = (request.Reason ?? "").Trim();
        if (reason.Length < CardTopUpRequest.ReasonMinLength)
        {
            throw ValidationException.ForField("reason", CardTopUpRequest.ReasonLengthMessage);
        }

        await using var dbTransaction = await context.Database.BeginTransactionAsync(cancellationToken);

        var card = await context.Cards.Include(c => c.CardStatus).Include(c => c.Currency)
            .FirstOrDefaultAsync(c => c.Id == cardId, cancellationToken)
            ?? throw new NotFoundException(CardService.NotFound);
        if (card.CardStatus.Code != CardStatusCodes.Active)
        {
            throw new BusinessException(CardNotActive(card.Last4Digits));
        }

        if (!await context.Users.AnyAsync(u => u.Id == card.UserId && u.IsActive, cancellationToken))
        {
            throw new BusinessException(TopUpOwnerBlocked);
        }

        var transaction = await NewTransactionAsync(card, card, request.Amount, TransactionTypeCodes.TopUp, cancellationToken);
        transaction.SenderCardId = null;
        transaction.Note = reason;

        var oldValues = new { CardBalance = card.Balance.ToString("0.00", CultureInfo.InvariantCulture) };
        card.Balance += request.Amount;
        context.Transactions.Add(transaction);
        await SaveAsync(CardService.Conflict, cancellationToken);

        audit.Add(AuditActions.CardTopUp, nameof(Transaction), transaction.Id, currentUser.UserId, oldValues,
            new { CardBalance = card.Balance.ToString("0.00", CultureInfo.InvariantCulture) },
            string.Create(CultureInfo.InvariantCulture,
                $"Dopuna {request.Amount:0.00} {card.Currency.Code} na karticu •••• {card.Last4Digits}. Razlog: {reason}"));
        await SaveAsync(CardService.Conflict, cancellationToken);
        await dbTransaction.CommitAsync(cancellationToken);

        await PublishCompletedAsync(transaction, card.Currency.Code, cancellationToken);
        return await GetByIdAsync(transaction.Id, cancellationToken);
    }

    public Task<PagedResult<TransactionResponse>> GetMineAsync(TransactionSearchObject search,
        CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        var rows = WithMySide(Filter(Mine(userId), search, userId), userId, search.CardId);
        if (search.Direction == TransactionDirection.Sent)
        {
            rows = rows.Where(r => r.Sent);
        }
        else if (search.Direction == TransactionDirection.Received)
        {
            rows = rows.Where(r => !r.Sent);
        }

        return rows
            .OrderByDescending(r => r.Transaction.CreatedAt)
            .ThenByDescending(r => r.Transaction.Id)
            .Select(ToResponse)
            .ToPagedResultAsync(search, cancellationToken);
    }

    // Historija kartice: transakcije i štednja zajedno, jer oboje mijenja njen balans. Baza spoji i poreda samo ključeve
    // i vrati jednu stranicu, pa se redovi čitaju s još najviše dva upita, bez obzira na veličinu stranice
    public async Task<PagedResult<CardMovementResponse>> GetCardMovementsAsync(int cardId, BaseSearchObject search,
        CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        if (!await context.Cards.AnyAsync(c => c.Id == cardId && c.UserId == userId, cancellationToken))
        {
            throw new NotFoundException(CardService.NotFound);
        }

        // Pokreti obrisanog cilja su i dalje promijenili balans
        var onCard = context.SavingsMovements.IgnoreQueryFilters().AsNoTracking().Where(m => m.CardId == cardId);
        var savings = onCard;
        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            savings = savings.Where(m => m.SavingsGoal.Name.Contains(fts));
        }

        var keys = await Filter(Mine(userId), new TransactionSearchObject { CardId = cardId, Fts = search.Fts }, userId)
            .Select(t => new { t.CreatedAt, IsSavings = false, t.Id })
            .Concat(savings.Select(m => new { m.CreatedAt, IsSavings = true, m.Id }))
            .OrderByDescending(k => k.CreatedAt).ThenByDescending(k => k.IsSavings).ThenByDescending(k => k.Id)
            .ToPagedResultAsync(search, cancellationToken);

        var transactionIds = keys.Items.Where(k => !k.IsSavings).Select(k => k.Id).ToList();
        var savingsIds = keys.Items.Where(k => k.IsSavings).Select(k => k.Id).ToList();
        var transactions = transactionIds.Count == 0
            ? []
            : await WithMySide(Mine(userId).Where(t => transactionIds.Contains(t.Id)), userId, cardId)
                .Select(ToResponse)
                .ToDictionaryAsync(t => t.Id, cancellationToken);
        var movements = savingsIds.Count == 0
            ? []
            : await onCard.Where(m => savingsIds.Contains(m.Id))
                .Select(m => new
                {
                    m.Id,
                    Response = new CardSavingsResponse(m.SavingsGoal.IsDeleted ? null : m.SavingsGoalId, m.SavingsGoal.Name,
                        m.Type, m.Amount, m.Card.Currency.Code, m.CreatedAt),
                })
                .ToDictionaryAsync(m => m.Id, m => m.Response, cancellationToken);

        return new PagedResult<CardMovementResponse>(
            [.. keys.Items.Select(k => k.IsSavings
                ? new CardMovementResponse(null, movements[k.Id])
                : new CardMovementResponse(transactions[k.Id], null))],
            keys.TotalCount, keys.Page, keys.PageSize);
    }

    // Pošiljalac dodjeljuje kategoriju svom trošku i poslije prenosa, jer plaćanje zahtjeva i trajni nalog nastaju bez
    // nje. Primalac transakciju vidi, ali je ne kategoriše (403), a tuđa i ona koju primalac ne vidi (neuspjela) su 404. Kad je kategorija postavljena, Worker
    // ponovo provjerava budžet te kategorije (TransactionCategorized). Nije promjena novca, pa nema audita
    public async Task<TransactionResponse> SetCategoryAsync(int id, TransactionCategoryAssignRequest request,
        CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        await context.EnsureUserActiveAsync(userId, cancellationToken);

        var transaction = await context.Transactions.Include(t => t.TransactionType)
            .FirstOrDefaultAsync(t => t.Id == id && (t.SenderUserId == userId
                || (t.ReceiverUserId == userId && t.TransactionStatus.Code != TransactionStatusCodes.Failed)),
                cancellationToken)
            ?? throw new NotFoundException(NotFound);
        if (transaction.SenderUserId != userId)
        {
            throw new ForbiddenException(CategoryOnlySender);
        }

        if (!BudgetMath.SpendingTypes.Contains(transaction.TransactionType.Code))
        {
            throw new BusinessException(CategoryOnlyForPayments);
        }

        if (request.TransactionCategoryId is not null
            && !await context.TransactionCategories.AnyAsync(c => c.Id == request.TransactionCategoryId, cancellationToken))
        {
            throw ValidationException.ForField("transactionCategoryId", CategoryMissing);
        }

        if (transaction.TransactionCategoryId != request.TransactionCategoryId)
        {
            transaction.TransactionCategoryId = request.TransactionCategoryId;
            await context.SaveChangesAsync(cancellationToken);
            logger.LogInformation("Transakcija {TransactionId}: kategorija {CategoryId}, promijenio korisnik {UserId}.",
                transaction.Id, request.TransactionCategoryId, userId);

            if (request.TransactionCategoryId is not null)
            {
                await PublishCategorizedAsync(transaction.Id, cancellationToken);
            }
        }

        return await GetMineByIdAsync(transaction.Id, cancellationToken);
    }

    public async Task<TransactionResponse> GetMineByIdAsync(int id, CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        return await WithMySide(Mine(userId).Where(t => t.Id == id), userId, null)
            .Select(ToResponse)
            .FirstOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException(NotFound);
    }

    // Admin vidi sve transakcije, i neuspjele, jer nadzire cijeli sistem
    public Task<PagedResult<AdminTransactionResponse>> GetAllAsync(AdminTransactionSearchObject search,
        CancellationToken cancellationToken = default) =>
        AdminRows(AdminFilter(context.Transactions.AsNoTracking(), search)
                .OrderByDescending(t => t.CreatedAt)
                .ThenByDescending(t => t.Id))
            .ToPagedResultAsync(search, cancellationToken);

    public async Task<AdminTransactionResponse> GetByIdAsync(int id, CancellationToken cancellationToken = default) =>
        await AdminRows(context.Transactions.AsNoTracking().Where(t => t.Id == id))
            .FirstOrDefaultAsync(cancellationToken)
        ?? throw new NotFoundException(NotFound);

    // Token blokiranog korisnika važi do isteka, pa se račun provjerava i ovdje
    // Povrat ide na iste kartice kao original, u bilo kom statusu osim zatvorenog: izgubljena ili ukradena kartica
    // prima povrat, a vlasnik ga prebaci na drugu karticu
    private async Task<Card> ReversalCardAsync(int? cardId, CancellationToken cancellationToken)
    {
        var card = await context.Cards.Include(c => c.CardStatus).Include(c => c.Currency)
            .FirstOrDefaultAsync(c => c.Id == cardId, cancellationToken)
            ?? throw new BusinessException(ReversalCardMissing);
        if (card.CardStatus.Code == CardStatusCodes.Closed)
        {
            throw new BusinessException(ReversalCardClosed(card.Last4Digits));
        }

        return card;
    }

    // Pokušaj pripada neuspjelom terminu dok ne dođe sljedeći termin niza, računat od kasnijeg od datuma termina i datuma
    // zadnjeg pokušaja (isto pravilo kao poslije uspjeha). Tada je ponovni pokušaj istog termina, a inače nov termin s
    // prvim pokušajem. Nastavak naloga istog dana tako ponovo pokušava neuspio termin (pravilo iz 23), a zakašnjeli
    // termin (Worker je bio ugašen) dobija svoja tri pokušaja
    private async Task<StandingOrderExecution> NewExecutionAsync(StandingOrder order, DateTime dueAt,
        CancellationToken cancellationToken)
    {
        var last = await context.StandingOrderExecutions.AsNoTracking()
            .Where(e => e.StandingOrderId == order.Id)
            .OrderByDescending(e => e.Id)
            .Select(e => new { e.ScheduledFor, e.AttemptNumber, e.Status, e.CreatedAt })
            .FirstOrDefaultAsync(cancellationToken);

        if (last is { Status: StandingOrderExecutionStatus.Failed }
            && last.AttemptNumber < StandingOrderStateMachine.MaxAttemptsPerRun)
        {
            var nextTerm = NextRunCalculator.NextRunAfterExecutionUtc(order.Frequency, order.StartDate, order.EndDate,
                last.ScheduledFor, last.CreatedAt);
            if (nextTerm is null || dueAt < nextTerm)
            {
                return new StandingOrderExecution
                {
                    StandingOrderId = order.Id,
                    ScheduledFor = last.ScheduledFor,
                    AttemptNumber = last.AttemptNumber + 1,
                };
            }
        }

        return new StandingOrderExecution { StandingOrderId = order.Id, ScheduledFor = dueAt, AttemptNumber = 1 };
    }

    // Razlog neuspjeha trajnog naloga ili null kad se može platiti. Poruke su iste kao kod ručnog prenosa. Kartica koja
    // prestane biti aktivna već pauzira nalog (23), pa se ovo dešava kad je kartica promijenjena u međuvremenu
    private async Task<string?> StandingOrderFailureAsync(StandingOrder order, Card? toCard,
        CancellationToken cancellationToken)
    {
        var fromCard = order.SourceCard;
        if (!await context.Users.AnyAsync(u => u.Id == order.UserId && u.IsActive, cancellationToken))
        {
            return AuthService.AccountBlocked;
        }

        // Kad Worker krene poslije pauze, nalog i istek iste kartice obrađuju dva consumera, pa nalog može stići prvi
        if (fromCard.CardStatus.Code != CardStatusCodes.Active || CardService.IsPastExpiry(fromCard))
        {
            return CardNotActive(fromCard.Last4Digits);
        }

        if (!await CanReceiveAsync(order.RecipientUserId, cancellationToken))
        {
            return RecipientNotFound;
        }

        if (toCard is null)
        {
            return RecipientHasNoCard(fromCard.Currency.Code);
        }

        return fromCard.Balance < order.Amount ? InsufficientFunds(fromCard.Last4Digits) : null;
    }

    // Prelaz koji pravi sistem (Worker), pa audit nema aktera
    private void ChangeStandingOrderStatus(StandingOrder order, StandingOrderStatus toStatus, string description)
    {
        StandingOrderStateMachine.EnsureCanChange(order.Status, toStatus);
        audit.Add(AuditActions.StandingOrderStatusChanged, nameof(StandingOrder), order.Id, null,
            new { Status = order.Status.ToString() }, new { Status = toStatus.ToString() }, description);
        order.Status = toStatus;
    }

    private static decimal AmountToMove(Card fromCard, decimal? requested)
    {
        if (CardStateMachine.MovesWholeBalance(fromCard.CardStatus.Code))
        {
            // Poslan iznos se odbija, da korisnik ne misli da je prebacio samo dio
            if (requested is not null)
            {
                throw ValidationException.ForField("amount", WholeBalanceOnly);
            }

            return fromCard.Balance > 0 ? fromCard.Balance : throw new BusinessException(NothingToMove);
        }

        if (requested is not { } amount || !Money.IsValidAmount(amount))
        {
            throw ValidationException.ForField("amount", Money.InvalidAmount);
        }

        return amount <= fromCard.Balance
            ? amount
            : throw ValidationException.ForField("amount", InsufficientFunds(fromCard.Last4Digits));
    }

    private Task<Card?> OwnCardAsync(int userId, int cardId, CancellationToken cancellationToken) =>
        context.Cards.Include(c => c.CardStatus).Include(c => c.Currency)
            .FirstOrDefaultAsync(c => c.Id == cardId && c.UserId == userId, cancellationToken);

    private async Task<Transaction> NewTransactionAsync(Card fromCard, Card toCard, decimal amount, string typeCode,
        CancellationToken cancellationToken) => new()
    {
        ReferenceNumber = TransactionReference.New(DateTime.UtcNow),
        SenderUserId = fromCard.UserId,
        ReceiverUserId = toCard.UserId,
        SenderCardId = fromCard.Id,
        ReceiverCardId = toCard.Id,
        Amount = amount,
        CurrencyId = fromCard.CurrencyId,
        TransactionType = await context.TransactionTypes.SingleAsync(t => t.Code == typeCode, cancellationToken),
        TransactionStatus = await context.TransactionStatuses
            .SingleAsync(s => s.Code == TransactionStatusCodes.Completed, cancellationToken),
    };

    // Prenos, prebacivanje balansa i plaćanje zahtjeva: knjiženje, Commit, pa događaj tek poslije Commit. Poruka
    // konflikta je ona koju korisnik razumije za svoju akciju (plaćanje zahtjeva ima svoju)
    private async Task<TransactionResponse> PostAsync(IDbContextTransaction dbTransaction, Transaction transaction,
        Card fromCard, Card toCard, string description, string conflictMessage, CancellationToken cancellationToken)
    {
        await BookAsync(transaction, fromCard, toCard, transaction.SenderUserId, description, conflictMessage,
            cancellationToken);
        await dbTransaction.CommitAsync(cancellationToken);

        await PublishCompletedAsync(transaction, fromCard.Currency.Code, cancellationToken);
        return await GetMineByIdAsync(transaction.Id, cancellationToken);
    }

    // Knjiženje zajedničko za sve akcije koje pomjeraju novac: oba balansa, transakcija, pa audit s njenim Id-em, u DB
    // transakciji koju je otvorio pozivalac. Akter je pošiljalac, a kod odobrenog poništenja admin. Izmjene koje
    // pozivalac napravi prije (status zahtjeva, audit prelaza) upisuje prvo snimanje
    private async Task BookAsync(Transaction transaction, Card fromCard, Card toCard, int actorUserId, string description,
        string conflictMessage, CancellationToken cancellationToken)
    {
        var oldValues = Balances(fromCard, toCard);
        fromCard.Balance -= transaction.Amount;
        toCard.Balance += transaction.Amount;

        context.Transactions.Add(transaction);
        await SaveAsync(conflictMessage, cancellationToken);

        audit.Add(AuditActions.TransactionCompleted, nameof(Transaction), transaction.Id, actorUserId,
            oldValues, Balances(fromCard, toCard), description);
        await SaveAsync(conflictMessage, cancellationToken);
    }

    // Primalac je drugi aktivan korisnik. Za nepostojeći, blokiran, admin i nepotvrđen račun poruka je ista, da se ne
    // otkriva stanje tuđeg računa. Novac ide na podrazumijevanu karticu ako je aktivna i u istoj valuti, inače na
    // najstariju takvu karticu
    private async Task<Card> FindRecipientCardAsync(int userId, int toUserId, Card fromCard,
        CancellationToken cancellationToken)
    {
        if (toUserId == userId)
        {
            throw ValidationException.ForField("toUserId", CannotSendToSelf);
        }

        if (!await CanReceiveAsync(toUserId, cancellationToken))
        {
            throw ValidationException.ForField("toUserId", RecipientNotFound);
        }

        return await ActiveCardInCurrencyAsync(toUserId, fromCard.CurrencyId, cancellationToken)
            ?? throw ValidationException.ForField("toUserId", RecipientHasNoCard(fromCard.Currency.Code));
    }

    private Task<bool> CanReceiveAsync(int userId, CancellationToken cancellationToken) =>
        context.Users.AnyAsync(u => u.Id == userId && u.IsActive && u.EmailConfirmed && u.Role.Name == AppRoles.User,
            cancellationToken);

    private Task<Card?> ActiveCardInCurrencyAsync(int userId, int currencyId, CancellationToken cancellationToken) =>
        context.Cards
            .Where(c => c.UserId == userId && c.CurrencyId == currencyId && c.CardStatus.Code == CardStatusCodes.Active)
            .OrderByDescending(c => c.IsDefault)
            .ThenBy(c => c.CreatedAt)
            .ThenBy(c => c.Id)
            .FirstOrDefaultAsync(cancellationToken);

    // Dva istovremena prenosa nad istom karticom: drugi naiđe na RowVersion i dobija poruku umjesto greške servera.
    // Isto važi za dva plaćanja istog zahtjeva (Status zahtjeva je concurrency token). Transakcija se tada vraća, jer
    // Commit nije pozvan
    private async Task SaveAsync(string conflictMessage, CancellationToken cancellationToken)
    {
        try
        {
            await context.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateException)
        {
            throw new BusinessException(conflictMessage);
        }
    }

    // Prenos je već knjižen, pa greška reda ne smije korisniku javiti da prenos nije uspio. Ostaje u logu
    private async Task PublishCompletedAsync(Transaction transaction, string currencyCode, CancellationToken cancellationToken)
    {
        var message = new TransactionCompleted(Guid.NewGuid(), transaction.Id, transaction.SenderUserId,
            transaction.ReceiverUserId, transaction.Amount, currencyCode, transaction.TransactionCategoryId, transaction.CreatedAt);
        try
        {
            await publisher.PublishEventAsync(ExchangeNames.TransactionCompleted, message, cancellationToken);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            logger.LogError(ex, "Transakcija {TransactionId} nije objavljena na exchange.", transaction.Id);
        }

        logger.LogInformation("Transakcija {TransactionId} knjižena: korisnik {SenderUserId} → korisnik {ReceiverUserId}.",
            transaction.Id, transaction.SenderUserId, transaction.ReceiverUserId);
    }

    // Kategorija je već snimljena, pa greška reda ne smije korisniku javiti da izmjena nije uspjela. Ostaje u logu
    private async Task PublishCategorizedAsync(int transactionId, CancellationToken cancellationToken)
    {
        try
        {
            await publisher.PublishAsync(QueueNames.TransactionCategorized,
                new TransactionCategorized(Guid.NewGuid(), transactionId), cancellationToken);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            logger.LogError(ex, "Kategorija transakcije {TransactionId} nije objavljena na red.", transactionId);
        }
    }

    // Moje transakcije: sve koje sam poslao i uspjele koje sam primio. Neuspjeli prenos primaocu ništa nije promijenio
    private IQueryable<Transaction> Mine(int userId) =>
        context.Transactions.AsNoTracking().VisibleTo(userId);

    private static IQueryable<Transaction> Filter(IQueryable<Transaction> query, TransactionSearchObject search, int userId)
    {
        EnsureValidRanges(search.DateFrom, search.DateTo, search.AmountFrom, search.AmountTo);

        // CreatedAt je u UTC-u, pa se granice perioda porede kao UTC trenuci, bez obzira na zonu u kojoj su poslane
        if (search.DateFrom is not null)
        {
            var from = search.DateFrom.Value.UtcDateTime;
            query = query.Where(t => t.CreatedAt >= from);
        }

        // Kraj perioda je isključiv: početak dana poslije zadnjeg izabranog
        if (search.DateTo is not null)
        {
            var to = search.DateTo.Value.UtcDateTime;
            query = query.Where(t => t.CreatedAt < to);
        }

        if (search.TransactionTypeId is not null)
        {
            query = query.Where(t => t.TransactionTypeId == search.TransactionTypeId);
        }

        if (search.TransactionStatusId is not null)
        {
            query = query.Where(t => t.TransactionStatusId == search.TransactionStatusId);
        }

        // Samo moja strana transakcije, da filter ne otkriva tuđe kartice
        if (search.CardId is not null)
        {
            query = query.Where(t => (t.SenderUserId == userId && t.SenderCardId == search.CardId)
                || (t.ReceiverUserId == userId && t.ReceiverCardId == search.CardId));
        }

        if (search.AmountFrom is not null)
        {
            query = query.Where(t => t.Amount >= search.AmountFrom);
        }

        if (search.AmountTo is not null)
        {
            query = query.Where(t => t.Amount <= search.AmountTo);
        }

        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            query = query.Where(t => (t.Note != null && t.Note.Contains(fts))
                || t.ReferenceNumber.Contains(fts)
                || (t.SenderUserId == userId
                    ? t.ReceiverUser.FirstName.Contains(fts) || t.ReceiverUser.LastName.Contains(fts)
                        || t.ReceiverUser.Username.Contains(fts)
                    : t.SenderUser.FirstName.Contains(fts) || t.SenderUser.LastName.Contains(fts)
                        || t.SenderUser.Username.Contains(fts)));
        }

        return query;
    }

    // Admin filter: korisnik i kartica su bilo koja strana transakcije, a Fts traži po imenu obje strane. Dijele ga
    // admin lista i PDF izvještaj, da izvještaj bude tačno prikazani skup liste
    internal static IQueryable<Transaction> AdminFilter(IQueryable<Transaction> query, AdminTransactionSearchObject search)
    {
        EnsureValidRanges(search.DateFrom, search.DateTo, search.AmountFrom, search.AmountTo);

        if (search.DateFrom is not null)
        {
            var from = search.DateFrom.Value.UtcDateTime;
            query = query.Where(t => t.CreatedAt >= from);
        }

        if (search.DateTo is not null)
        {
            var to = search.DateTo.Value.UtcDateTime;
            query = query.Where(t => t.CreatedAt < to);
        }

        if (search.TransactionTypeId is not null)
        {
            query = query.Where(t => t.TransactionTypeId == search.TransactionTypeId);
        }

        if (search.TransactionStatusId is not null)
        {
            query = query.Where(t => t.TransactionStatusId == search.TransactionStatusId);
        }

        if (search.UserId is not null)
        {
            query = query.Where(t => t.SenderUserId == search.UserId || t.ReceiverUserId == search.UserId);
        }

        if (search.CardId is not null)
        {
            query = query.Where(t => t.SenderCardId == search.CardId || t.ReceiverCardId == search.CardId);
        }

        if (search.AmountFrom is not null)
        {
            query = query.Where(t => t.Amount >= search.AmountFrom);
        }

        if (search.AmountTo is not null)
        {
            query = query.Where(t => t.Amount <= search.AmountTo);
        }

        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            query = query.Where(t => (t.Note != null && t.Note.Contains(fts))
                || t.ReferenceNumber.Contains(fts)
                || (t.SenderUser.FirstName + " " + t.SenderUser.LastName).Contains(fts)
                || t.SenderUser.Username.Contains(fts)
                || (t.ReceiverUser.FirstName + " " + t.ReceiverUser.LastName).Contains(fts)
                || t.ReceiverUser.Username.Contains(fts));
        }

        return query;
    }

    // Period i iznos: kraj ne smije biti prije početka. Istu provjeru koriste korisnička i admin lista transakcija i
    // admin lista zahtjeva za novac (bez iznosa)
    internal static void EnsureValidRanges(DateTimeOffset? dateFrom, DateTimeOffset? dateTo, decimal? amountFrom,
        decimal? amountTo)
    {
        var errors = new Dictionary<string, string[]>();
        if (dateFrom > dateTo)
        {
            errors["dateTo"] = [DateRangeInvalid];
        }

        if (amountFrom > amountTo)
        {
            errors["amountTo"] = [AmountRangeInvalid];
        }

        if (errors.Count > 0)
        {
            throw new ValidationException(errors);
        }
    }

    // Obje strane i ocjena anomalije u jednom upitu (anomalija je podupit, jer transakcija nema navigaciju na nju)
    private IQueryable<AdminTransactionResponse> AdminRows(IQueryable<Transaction> query) =>
        query.Select(t => new AdminTransactionResponse(
            t.Id,
            t.ReferenceNumber,
            t.Amount,
            t.Currency.Code,
            t.TransactionType.Code,
            t.TransactionType.Name,
            t.TransactionStatus.Code,
            t.TransactionStatus.Name,
            t.TransactionCategory != null ? t.TransactionCategory.Name : null,
            t.Note,
            t.SenderUserId,
            t.SenderUser.FirstName,
            t.SenderUser.LastName,
            t.SenderUser.PhotoKey,
            t.SenderCardId,
            t.SenderCard != null ? t.SenderCard.Last4Digits : null,
            t.ReceiverUserId,
            t.ReceiverUser.FirstName,
            t.ReceiverUser.LastName,
            t.ReceiverUser.PhotoKey,
            t.ReceiverCardId,
            t.ReceiverCard != null ? t.ReceiverCard.Last4Digits : null,
            context.TransactionAnomalies.Where(a => a.TransactionId == t.Id && a.IsAnomaly)
                .Select(a => (decimal?)a.Score)
                .FirstOrDefault(),
            t.CreatedAt));

    // Transakcija i strana s koje je gledam. Prenos između mojih kartica ima mene i kao pošiljaoca i kao primaoca, pa
    // je moja strana pošiljalac kad sam poslao i (ako lista ima filter kartice) kad je ta kartica kartica pošiljaoca.
    // Na izvornoj kartici je tako poslano, a na ciljnoj primljeno. Kod prenosa drugom korisniku to je isto kao
    // "ja sam pošiljalac". Dopuna je uvijek primljena, iako je vlasnik upisan i kao pošiljalac
    private sealed class MyTransaction
    {
        public Transaction Transaction { get; init; } = null!;
        public bool Sent { get; init; }
    }

    private static IQueryable<MyTransaction> WithMySide(IQueryable<Transaction> query, int userId, int? cardId) =>
        query.Select(t => new MyTransaction
        {
            Transaction = t,
            Sent = t.SenderUserId == userId && t.TransactionType.Code != TransactionTypeCodes.TopUp
                && (cardId == null || t.SenderCardId == cardId),
        });

    // Polja zavise od strane (smjer, moja kartica, druga strana), pa projekcija ide ručno, i dalje u jednom upitu
    private static readonly Expression<Func<MyTransaction, TransactionResponse>> ToResponse = r => new TransactionResponse(
        r.Transaction.Id,
        r.Transaction.ReferenceNumber,
        r.Sent ? TransactionDirection.Sent : TransactionDirection.Received,
        r.Transaction.Amount,
        r.Transaction.Currency.Code,
        r.Transaction.TransactionType.Code,
        r.Transaction.TransactionType.Name,
        r.Transaction.TransactionStatus.Code,
        r.Transaction.TransactionStatus.Name,
        r.Transaction.TransactionCategoryId,
        r.Transaction.TransactionCategory != null ? r.Transaction.TransactionCategory.Name : null,
        r.Transaction.Note,
        r.Sent ? r.Transaction.SenderCardId : r.Transaction.ReceiverCardId,
        r.Sent
            ? (r.Transaction.SenderCard != null ? r.Transaction.SenderCard.Last4Digits : null)
            : (r.Transaction.ReceiverCard != null ? r.Transaction.ReceiverCard.Last4Digits : null),
        r.Sent ? r.Transaction.ReceiverUserId : r.Transaction.SenderUserId,
        r.Sent ? r.Transaction.ReceiverUser.FirstName : r.Transaction.SenderUser.FirstName,
        r.Sent ? r.Transaction.ReceiverUser.LastName : r.Transaction.SenderUser.LastName,
        r.Sent ? r.Transaction.ReceiverUser.PhotoKey : r.Transaction.SenderUser.PhotoKey,
        r.Sent
            ? (r.Transaction.ReceiverCard != null ? r.Transaction.ReceiverCard.Last4Digits : null)
            : (r.Transaction.SenderCard != null ? r.Transaction.SenderCard.Last4Digits : null),
        r.Transaction.CreatedAt);

    // Balansi kao tekst s dvije decimale, isto kao u ranijim zapisima traga
    private static object Balances(Card fromCard, Card toCard) => new
    {
        FromCardBalance = fromCard.Balance.ToString("0.00", CultureInfo.InvariantCulture),
        ToCardBalance = toCard.Balance.ToString("0.00", CultureInfo.InvariantCulture),
    };
}
