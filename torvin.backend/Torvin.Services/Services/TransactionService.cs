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
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Messaging;
using Torvin.Services.Security;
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
}

// Interni prenos s kartice prijavljenog korisnika na karticu drugog korisnika, prebacivanje balansa izgubljene ili
// ukradene kartice na svoju karticu, i historija iz pogleda učesnika. Prenos je u valuti kartice pošiljaoca, a primalac
// mora imati aktivnu karticu u istoj valuti
public sealed class TransactionService(
    TorvinDbContext context,
    ICurrentUserService currentUser,
    IMessagePublisher publisher,
    ILogger<TransactionService> logger) : ITransactionService
{
    public const string CardNotFound = "Kartica nije pronađena.";
    public const string CannotSendToSelf = "Ne možete poslati novac sebi.";
    public const string RecipientNotFound = "Primalac nije pronađen.";
    public const string CategoryMissing = "Odabrana kategorija ne postoji.";
    public const string NotFound = "Transakcija nije pronađena.";
    public const string DateRangeInvalid = "Datum do ne može biti prije datuma od.";
    public const string AmountRangeInvalid = "Iznos do ne može biti manji od iznosa od.";
    public const string NothingToMove = "Na kartici nema novca za prebacivanje.";
    public const string SameCard = "Odaberite drugu karticu.";

    public static string CardNotActive(string last4) => $"Kartica •••• {last4} nije aktivna.";

    public static string RecipientHasNoCard(string currencyCode) => $"Primalac nema aktivnu karticu u valuti {currencyCode}.";

    public static string InsufficientFunds(string last4) => $"Nedovoljno sredstava na kartici •••• {last4}.";

    public static string CurrencyMismatch(string currencyCode) => $"Odaberite aktivnu karticu u valuti {currencyCode}.";

    public async Task<TransactionResponse> CreateAsync(TransactionInsertRequest request,
        CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;

        // Provjere se ponavljaju i ovdje, jer servis mogu zvati i testovi i drugi servisi bez validacije modela
        if (!Money.IsValidAmount(request.Amount))
        {
            throw FieldError("amount", Money.InvalidAmount);
        }

        await EnsureUserActiveAsync(userId, cancellationToken);

        // Dva snimanja (prenos, pa audit s Id-em transakcije) su jedna cjelina. Bez Commit se oba vraćaju
        await using var dbTransaction = await context.Database.BeginTransactionAsync(cancellationToken);

        var fromCard = await context.Cards.Include(c => c.CardStatus).Include(c => c.Currency)
            .FirstOrDefaultAsync(c => c.Id == request.FromCardId && c.UserId == userId, cancellationToken)
            ?? throw FieldError("fromCardId", CardNotFound);
        if (fromCard.CardStatus.Code != CardStatusCodes.Active)
        {
            throw FieldError("fromCardId", CardNotActive(fromCard.Last4Digits));
        }

        var toCard = await FindRecipientCardAsync(userId, request.ToUserId, fromCard, cancellationToken);

        if (request.TransactionCategoryId is not null
            && !await context.TransactionCategories.AnyAsync(c => c.Id == request.TransactionCategoryId, cancellationToken))
        {
            throw FieldError("transactionCategoryId", CategoryMissing);
        }

        if (fromCard.Balance < request.Amount)
        {
            throw FieldError("amount", InsufficientFunds(fromCard.Last4Digits));
        }

        var transaction = await NewTransactionAsync(fromCard, toCard, request.Amount, TransactionTypeCodes.Transfer,
            cancellationToken);
        transaction.TransactionCategoryId = request.TransactionCategoryId;
        transaction.Note = string.IsNullOrWhiteSpace(request.Note) ? null : request.Note.Trim();

        return await PostAsync(dbTransaction, transaction, fromCard, toCard, string.Create(CultureInfo.InvariantCulture,
            $"Prenos {request.Amount:0.00} {fromCard.Currency.Code} s kartice •••• {fromCard.Last4Digits} na karticu •••• {toCard.Last4Digits}."),
            cancellationToken);
    }

    // Cijeli balans izgubljene ili ukradene kartice ide na moju aktivnu karticu iste valute. Izvorna kartica ostaje u
    // svom statusu s balansom 0, pa je admin može zatvoriti
    public async Task<TransactionResponse> MoveBalanceAsync(int fromCardId, CardBalanceMoveRequest request,
        CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        await EnsureUserActiveAsync(userId, cancellationToken);

        await using var dbTransaction = await context.Database.BeginTransactionAsync(cancellationToken);

        // Izvorna kartica je u ruti, pa tuđa daje 404 kao i ostale akcije kartice
        var fromCard = await OwnCardAsync(userId, fromCardId, cancellationToken)
            ?? throw new NotFoundException(CardService.NotFound);
        CardStateMachine.EnsureCanMoveBalance(fromCard.CardStatus.Code);
        if (fromCard.Balance <= 0)
        {
            throw new BusinessException(NothingToMove);
        }

        if (request.ToCardId == fromCard.Id)
        {
            throw FieldError("toCardId", SameCard);
        }

        var toCard = await OwnCardAsync(userId, request.ToCardId, cancellationToken)
            ?? throw FieldError("toCardId", CardNotFound);
        if (toCard.CardStatus.Code != CardStatusCodes.Active)
        {
            throw FieldError("toCardId", CardNotActive(toCard.Last4Digits));
        }

        if (toCard.CurrencyId != fromCard.CurrencyId)
        {
            throw FieldError("toCardId", CurrencyMismatch(fromCard.Currency.Code));
        }

        var amount = fromCard.Balance;
        var transaction = await NewTransactionAsync(fromCard, toCard, amount, TransactionTypeCodes.OwnCardTransfer,
            cancellationToken);
        return await PostAsync(dbTransaction, transaction, fromCard, toCard, string.Create(CultureInfo.InvariantCulture,
            $"Prebacivanje balansa {amount:0.00} {fromCard.Currency.Code} s kartice •••• {fromCard.Last4Digits} ({fromCard.CardStatus.Name}) na karticu •••• {toCard.Last4Digits}."),
            cancellationToken);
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

    public async Task<TransactionResponse> GetMineByIdAsync(int id, CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        return await WithMySide(Mine(userId).Where(t => t.Id == id), userId, null)
            .Select(ToResponse)
            .FirstOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException(NotFound);
    }

    // Token blokiranog korisnika važi do isteka, pa se račun provjerava i ovdje
    private async Task EnsureUserActiveAsync(int userId, CancellationToken cancellationToken)
    {
        if (!await context.Users.AnyAsync(u => u.Id == userId && u.IsActive, cancellationToken))
        {
            throw new ForbiddenException(AuthService.AccountBlocked);
        }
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

    // Knjiženje zajedničko za prenos i prebacivanje balansa: oba balansa, transakcija, pa audit s njenim Id-em, sve u
    // jednoj DB transakciji koju je otvorio pozivalac. Događaj se objavljuje tek poslije Commit
    private async Task<TransactionResponse> PostAsync(IDbContextTransaction dbTransaction, Transaction transaction,
        Card fromCard, Card toCard, string description, CancellationToken cancellationToken)
    {
        var oldValues = Balances(fromCard, toCard);
        fromCard.Balance -= transaction.Amount;
        toCard.Balance += transaction.Amount;

        context.Transactions.Add(transaction);
        await SaveAsync(cancellationToken);

        context.AuditLogs.Add(new AuditLog
        {
            ActorUserId = transaction.SenderUserId,
            Action = AuditActions.TransactionCompleted,
            EntityType = nameof(Transaction),
            EntityId = transaction.Id,
            OldValues = oldValues,
            NewValues = Balances(fromCard, toCard),
            Description = description,
        });
        await SaveAsync(cancellationToken);
        await dbTransaction.CommitAsync(cancellationToken);

        await PublishCompletedAsync(transaction, fromCard.Currency.Code, cancellationToken);
        return await GetMineByIdAsync(transaction.Id, cancellationToken);
    }

    // Primalac je drugi aktivan korisnik. Za nepostojeći, blokiran, admin i nepotvrđen račun poruka je ista, da se ne
    // otkriva stanje tuđeg računa. Novac ide na podrazumijevanu karticu ako je aktivna i u istoj valuti, inače na
    // najstariju takvu karticu
    private async Task<Card> FindRecipientCardAsync(int userId, int toUserId, Card fromCard,
        CancellationToken cancellationToken)
    {
        if (toUserId == userId)
        {
            throw FieldError("toUserId", CannotSendToSelf);
        }

        if (!await context.Users.AnyAsync(u => u.Id == toUserId && u.IsActive && u.EmailConfirmed
                && u.Role.Name == AppRoles.User, cancellationToken))
        {
            throw FieldError("toUserId", RecipientNotFound);
        }

        return await context.Cards
            .Where(c => c.UserId == toUserId && c.CurrencyId == fromCard.CurrencyId
                && c.CardStatus.Code == CardStatusCodes.Active)
            .OrderByDescending(c => c.IsDefault)
            .ThenBy(c => c.CreatedAt)
            .ThenBy(c => c.Id)
            .FirstOrDefaultAsync(cancellationToken)
            ?? throw FieldError("toUserId", RecipientHasNoCard(fromCard.Currency.Code));
    }

    // Dva istovremena prenosa nad istom karticom: drugi naiđe na RowVersion i dobija poruku umjesto greške servera.
    // Transakcija se tada vraća, jer Commit nije pozvan
    private async Task SaveAsync(CancellationToken cancellationToken)
    {
        try
        {
            await context.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateException)
        {
            throw new BusinessException(CardService.Conflict);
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

    // Moje transakcije: sve koje sam poslao i uspjele koje sam primio. Neuspjeli prenos primaocu ništa nije promijenio
    private IQueryable<Transaction> Mine(int userId) =>
        context.Transactions.AsNoTracking().Where(t => t.SenderUserId == userId
            || (t.ReceiverUserId == userId && t.TransactionStatus.Code != TransactionStatusCodes.Failed));

    private static IQueryable<Transaction> Filter(IQueryable<Transaction> query, TransactionSearchObject search, int userId)
    {
        var errors = new Dictionary<string, string[]>();
        if (search.DateFrom > search.DateTo)
        {
            errors["dateTo"] = [DateRangeInvalid];
        }

        if (search.AmountFrom > search.AmountTo)
        {
            errors["amountTo"] = [AmountRangeInvalid];
        }

        if (errors.Count > 0)
        {
            throw new ValidationException(errors);
        }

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

    // Transakcija i strana s koje je gledam. Prenos između mojih kartica ima mene i kao pošiljaoca i kao primaoca, pa
    // je moja strana pošiljalac kad sam poslao i (ako lista ima filter kartice) kad je ta kartica kartica pošiljaoca.
    // Na izvornoj kartici je tako poslano, a na ciljnoj primljeno. Kod prenosa drugom korisniku to je isto kao
    // "ja sam pošiljalac"
    private sealed class MyTransaction
    {
        public Transaction Transaction { get; init; } = null!;
        public bool Sent { get; init; }
    }

    private static IQueryable<MyTransaction> WithMySide(IQueryable<Transaction> query, int userId, int? cardId) =>
        query.Select(t => new MyTransaction
        {
            Transaction = t,
            Sent = t.SenderUserId == userId && (cardId == null || t.SenderCardId == cardId),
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
        r.Sent
            ? (r.Transaction.ReceiverCard != null ? r.Transaction.ReceiverCard.Last4Digits : null)
            : (r.Transaction.SenderCard != null ? r.Transaction.SenderCard.Last4Digits : null),
        r.Transaction.CreatedAt);

    private static string Balances(Card fromCard, Card toCard) => string.Create(CultureInfo.InvariantCulture,
        $$"""{"FromCardBalance":"{{fromCard.Balance:0.00}}","ToCardBalance":"{{toCard.Balance:0.00}}"}""");

    private static ValidationException FieldError(string field, string message) =>
        new(new Dictionary<string, string[]> { [field] = [message] });
}
