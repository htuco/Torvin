using System.Globalization;
using Mapster;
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
using Torvin.Services.StateMachines;

namespace Torvin.Services.Services;

public interface ICardService
{
    Task<PagedResult<CardResponse>> GetMineAsync(CardSearchObject search, CancellationToken cancellationToken = default);

    Task<CardResponse> GetMineByIdAsync(int id, CancellationToken cancellationToken = default);

    Task<IReadOnlyList<CardResponse>> GetMineOpenAsync(CancellationToken cancellationToken = default);

    Task<CardResponse> CreateAsync(CardInsertRequest request, CancellationToken cancellationToken = default);

    Task<CardResponse> VerifyAsync(int id, CardVerifyRequest request, CancellationToken cancellationToken = default);

    Task ResendCodeAsync(int id, CancellationToken cancellationToken = default);

    Task<CardResponse> SetDefaultAsync(int id, CancellationToken cancellationToken = default);

    Task<CardResponse> BlockAsync(int id, CancellationToken cancellationToken = default);

    Task<CardResponse> UnblockAsync(int id, CancellationToken cancellationToken = default);

    Task<CardResponse> ReportAsync(int id, CardReportRequest request, CancellationToken cancellationToken = default);

    Task<CardResponse> CancelAsync(int id, CancellationToken cancellationToken = default);

    Task<PagedResult<CardResponse>> GetAllAsync(AdminCardSearchObject search, CancellationToken cancellationToken = default);

    Task<CardResponse> ChangeStatusAsync(int id, CardStatusChangeRequest request, CancellationToken cancellationToken = default);

    Task<bool> ExpireAsync(CardExpiryDue message, CancellationToken cancellationToken = default);

    Task<CardResponse> GetByIdAsync(int id, CancellationToken cancellationToken = default);

    Task BlockCardsAsync(int userId, string reason, CancellationToken cancellationToken = default);
}

// Kartice korisnika i ručna promjena statusa od strane admina. Svaki prelaz ide kroz CardStateMachine, ostavlja
// audit zapis u istom snimanju i poslije snimanja šalje CardStatusChanged. Kartica koja prestane biti aktivna u istom
// snimanju pauzira svoje aktivne trajne naloge
public sealed class CardService(
    TorvinDbContext context,
    ICurrentUserService currentUser,
    IEmailCodeService codes,
    IMessagePublisher publisher,
    IAuditService audit,
    ILogger<CardService> logger) : ICardService
{
    // Pravilo duplikata: korisnik ne gomila kartice, a izgubljene, ukradene i zatvorene se ne broje
    public const int MaxOpenCards = 5;
    public const int MaxExpiryYears = 10;

    public const string NotFound = "Kartica nije pronađena.";
    public static readonly string TooManyCards = $"Možete imati najviše {MaxOpenCards} kartica koje nisu zatvorene, prijavljene ni istekle.";
    public const string CardExpired = "Kartica je istekla. Unesite karticu koja još važi.";
    public static readonly string ExpiryTooFar = $"Datum isteka može biti najviše {MaxExpiryYears} godina unaprijed.";
    public const string CardTypeMissing = "Odabrani tip kartice ne postoji.";
    public const string CurrencyMissing = "Odabrana valuta ne postoji.";
    public const string StatusMissing = "Odabrani status ne postoji.";
    public const string CodeOnlyForPending = "Kod se šalje samo za karticu koja čeka aktivaciju.";
    public const string OnlyPendingIsActivated = "Kodom se aktivira samo kartica koja čeka aktivaciju.";
    public static readonly string ResendTooSoon =
        $"Novi kod možete tražiti {EmailCodeService.ResendInterval.TotalSeconds:0} sekundi poslije prethodnog.";
    public const string BlockedByAdmin = "Karticu je blokirao administrator. Obratite se podršci.";
    public const string BlockedBySystemAdmin = "Karticu je blokirao administrator sistema, pa njen status mijenja samo on.";
    public const string CloseNeedsZeroBalance = "Kartica s balansom većim od 0 ne može se zatvoriti.";
    public const string OnlyActiveDefault = "Samo aktivna kartica može biti primarna.";
    public const string Conflict = "Kartica je u međuvremenu promijenjena. Osvježite podatke i pokušajte ponovo.";

    private static readonly string[] OpenStatuses = [CardStatusCodes.Pending, CardStatusCodes.Active, CardStatusCodes.Blocked];

    // Iz ovih statusa se ne izlazi, pa kartica u njima ne može ostati podrazumijevana za primanje novca. Istekla ostaje
    // primarna kao i blokirana, jer je nije ugasio vlasnik, a uplate svejedno idu samo na aktivnu karticu
    private static readonly string[] FinalStatuses = [CardStatusCodes.Lost, CardStatusCodes.Stolen, CardStatusCodes.Closed];

    public async Task<PagedResult<CardResponse>> GetMineAsync(CardSearchObject search,
        CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        var page = await Newest(Filter(context.Cards.AsNoTracking().Where(c => c.UserId == userId), search))
            .ToPagedResultAsync<Card, CardResponse>(search, cancellationToken);
        return page with { Items = await WithAdminBlockAsync(page.Items, cancellationToken) };
    }

    public async Task<CardResponse> GetMineByIdAsync(int id, CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        var card = await context.Cards.AsNoTracking()
            .Where(c => c.Id == id && c.UserId == userId)
            .ProjectToType<CardResponse>()
            .FirstOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException(NotFound);
        return (await WithAdminBlockAsync([card], cancellationToken))[0];
    }

    // Kartice za Početnu: glavna je prva, a Take drži listu ograničenom i kad istovremeno dodavanje pređe granicu
    public async Task<IReadOnlyList<CardResponse>> GetMineOpenAsync(CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        var cards = await context.Cards.AsNoTracking()
            .Where(c => c.UserId == userId && OpenStatuses.Contains(c.CardStatus.Code))
            .OrderByDescending(c => c.IsDefault)
            .ThenByDescending(c => c.CreatedAt)
            .ThenByDescending(c => c.Id)
            .Take(MaxOpenCards)
            .ProjectToType<CardResponse>()
            .ToListAsync(cancellationToken);
        return await WithAdminBlockAsync(cards, cancellationToken);
    }

    public async Task<CardResponse> CreateAsync(CardInsertRequest request, CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        await EnsureReferencesExistAsync(request, cancellationToken);
        var (network, last4) = ReadNumber(request.CardNumber);
        var expiresAt = ReadExpiry(request.Expiry);

        var openCards = await context.Cards
            .CountAsync(c => c.UserId == userId && OpenStatuses.Contains(c.CardStatus.Code), cancellationToken);
        if (openCards >= MaxOpenCards)
        {
            throw new BusinessException(TooManyCards);
        }

        // Pun broj se ne čuva, pa se duplikat prepoznaje po mreži, zadnje 4 cifre i isteku
        if (await context.Cards.AnyAsync(c => c.UserId == userId && c.Network == network && c.Last4Digits == last4
                && c.ExpiresAt == expiresAt && OpenStatuses.Contains(c.CardStatus.Code), cancellationToken))
        {
            throw new BusinessException($"Kartica •••• {last4} je već dodana.");
        }

        var user = await context.Users.SingleAsync(u => u.Id == userId, cancellationToken);
        var card = new Card
        {
            User = user,
            CardTypeId = request.CardTypeId,
            CurrencyId = request.CurrencyId,
            CardStatus = await StatusAsync(CardStatusCodes.Pending, cancellationToken),
            Name = string.IsNullOrWhiteSpace(request.Name) ? null : request.Name.Trim(),
            Network = network,
            Last4Digits = last4,
            ExpiresAt = expiresAt,
        };
        string code;
        // Kartica i audit s njenim ID-em su dva snimanja jedne akcije
        await using (var dbTransaction = await context.Database.BeginTransactionAsync(cancellationToken))
        {
            context.Cards.Add(card);
            code = await codes.CreateForCardAsync(card, cancellationToken);
            await context.SaveChangesAsync(cancellationToken);
            audit.Add(AuditActions.CardCreated, nameof(Card), card.Id, userId, null,
                new { Status = CardStatusCodes.Pending }, $"Dodana je kartica •••• {last4}.");
            await context.SaveChangesAsync(cancellationToken);
            await dbTransaction.CommitAsync(cancellationToken);
        }

        // Mail se traži tek kad je kartica snimljena. Kartica tada već postoji, pa greška reda ne smije javiti da
        // dodavanje nije uspjelo (ponovni pokušaj bi dobio "već dodana"). Korisnik traži novi kod kroz resend-code
        await PublishCodeAsync(user, card, code, cancellationToken);
        logger.LogInformation("Korisnik {UserId} je dodao karticu {CardId}, čeka aktivaciju.", userId, card.Id);
        return await GetResponseAsync(card.Id, cancellationToken);
    }

    public async Task<CardResponse> VerifyAsync(int id, CardVerifyRequest request, CancellationToken cancellationToken = default)
    {
        var card = await LoadOwnAsync(id, cancellationToken);
        CardStateMachine.EnsureCanChange(card.CardStatus.Code, CardStatusCodes.Active, CardActor.Owner);

        // Blokirana kartica se deblokira, a ne aktivira: zaostao kod bi inače uklonio i blokadu administratora
        if (card.CardStatus.Code != CardStatusCodes.Pending)
        {
            throw new BusinessException(OnlyPendingIsActivated);
        }

        var token = await codes.FindValidForCardAsync(card.Id, request.Code, cancellationToken)
            ?? throw new BusinessException(AuthService.InvalidCode);

        var oldCode = await ApplyStatusAsync(card, CardStatusCodes.Active, CardActor.Owner,
            "Kartica je aktivirana kodom iz emaila.", cancellationToken);

        // Prva aktivna kartica prima novac kad se plaća korisniku, a ne kartici
        if (!await context.Cards.AnyAsync(c => c.UserId == card.UserId && c.IsDefault, cancellationToken))
        {
            card.IsDefault = true;
        }

        // UseAsync troši kod i u istom snimanju snima i aktivaciju kartice
        await SaveAsync(async () =>
        {
            if (!await codes.UseAsync(token, cancellationToken))
            {
                throw new BusinessException(AuthService.InvalidCode);
            }
        });

        await PublishStatusChangedAsync(card, oldCode, null, cancellationToken);
        return await GetResponseAsync(card.Id, cancellationToken);
    }

    public async Task ResendCodeAsync(int id, CancellationToken cancellationToken = default)
    {
        var card = await LoadOwnAsync(id, cancellationToken);
        if (card.CardStatus.Code != CardStatusCodes.Pending)
        {
            throw new BusinessException(CodeOnlyForPending);
        }

        if (!await codes.CanSendAsync(card.UserId, EmailTokenPurpose.CardActivation, cancellationToken))
        {
            throw new BusinessException(ResendTooSoon);
        }

        var user = await context.Users.SingleAsync(u => u.Id == card.UserId, cancellationToken);
        var code = await codes.CreateForCardAsync(card, cancellationToken);
        await SaveAsync(() => context.SaveChangesAsync(cancellationToken));
        await PublishCodeAsync(user, card, code, cancellationToken);
        logger.LogInformation("Korisnik {UserId} je dobio novi kod za karticu {CardId}.", user.Id, card.Id);
    }

    public async Task<CardResponse> SetDefaultAsync(int id, CancellationToken cancellationToken = default)
    {
        var card = await LoadOwnAsync(id, cancellationToken);
        if (card.CardStatus.Code != CardStatusCodes.Active)
        {
            throw new BusinessException(OnlyActiveDefault);
        }

        if (card.IsDefault)
        {
            return await GetResponseAsync(card.Id, cancellationToken);
        }

        // Jedinstveni indeks dozvoljava jednu primarnu po korisniku, pa se stara gasi prije nego što se nova upali.
        // Od dva istovremena zahtjeva drugi pada na RowVersion ili na indeksu i dobija konflikt
        await using var dbTransaction = await context.Database.BeginTransactionAsync(cancellationToken);
        var previous = await context.Cards.Where(c => c.UserId == card.UserId && c.IsDefault)
            .ToListAsync(cancellationToken);
        previous.ForEach(c => c.IsDefault = false);
        await SaveAsync(() => context.SaveChangesAsync(cancellationToken));

        card.IsDefault = true;
        audit.Add(AuditActions.CardDefaultChanged, nameof(Card), card.Id, currentUser.UserId,
            new { CardId = previous.FirstOrDefault()?.Id }, new { CardId = card.Id }, "Korisnik je promijenio primarnu karticu.");
        await SaveAsync(() => context.SaveChangesAsync(cancellationToken));
        await dbTransaction.CommitAsync(cancellationToken);

        return await GetResponseAsync(card.Id, cancellationToken);
    }

    public async Task<CardResponse> BlockAsync(int id, CancellationToken cancellationToken = default)
    {
        var card = await LoadOwnAsync(id, cancellationToken);
        return await ChangeAndSaveAsync(card, CardStatusCodes.Blocked, CardActor.Owner,
            "Korisnik je blokirao karticu.", null, cancellationToken);
    }

    public async Task<CardResponse> UnblockAsync(int id, CancellationToken cancellationToken = default)
    {
        var card = await LoadOwnAsync(id, cancellationToken);
        CardStateMachine.EnsureCanChange(card.CardStatus.Code, CardStatusCodes.Active, CardActor.Owner);
        await EnsureNotBlockedByAdminAsync(card.Id, cancellationToken);
        return await ChangeAndSaveAsync(card, CardStatusCodes.Active, CardActor.Owner,
            "Korisnik je deblokirao karticu.", null, cancellationToken);
    }

    // S prijavljene kartice vlasnik prebacuje cijeli balans, pa bi prijavom zaobišao blokadu administratora. Takva kartica već
    // ne radi, a kao izgubljenu je može označiti administrator
    public async Task<CardResponse> ReportAsync(int id, CardReportRequest request, CancellationToken cancellationToken = default)
    {
        var card = await LoadOwnAsync(id, cancellationToken);
        if (card.CardStatus.Code == CardStatusCodes.Blocked)
        {
            await EnsureNotBlockedByAdminAsync(card.Id, cancellationToken);
        }

        var stolen = request.Reason == CardReportReason.Stolen;
        var note = string.IsNullOrWhiteSpace(request.Note) ? null : request.Note.Trim();
        var description = note
            ?? (stolen ? "Korisnik je prijavio karticu kao ukradenu." : "Korisnik je prijavio karticu kao izgubljenu.");
        return await ChangeAndSaveAsync(card, stolen ? CardStatusCodes.Stolen : CardStatusCodes.Lost, CardActor.Owner,
            description, note, cancellationToken);
    }

    // Vlasnik zatvara samo karticu na čekanju (state machine): nema balans ni transakcija, pa nema šta da se čuva
    public async Task<CardResponse> CancelAsync(int id, CancellationToken cancellationToken = default)
    {
        var card = await LoadOwnAsync(id, cancellationToken);
        return await ChangeAndSaveAsync(card, CardStatusCodes.Closed, CardActor.Owner,
            "Korisnik je otkazao dodavanje kartice.", null, cancellationToken);
    }

    public async Task<PagedResult<CardResponse>> GetAllAsync(AdminCardSearchObject search,
        CancellationToken cancellationToken = default)
    {
        var query = AdminFilter(context.Cards.AsNoTracking(), search);
        var page = await Newest(query).ToPagedResultAsync<Card, CardResponse>(search, cancellationToken);
        return page with { Items = await WithAdminBlockAsync(page.Items, cancellationToken) };
    }

    public async Task<CardResponse> ChangeStatusAsync(int id, CardStatusChangeRequest request,
        CancellationToken cancellationToken = default)
    {
        var card = await context.Cards.Include(c => c.CardStatus).FirstOrDefaultAsync(c => c.Id == id, cancellationToken)
            ?? throw new NotFoundException(NotFound);
        var target = await context.CardStatuses.AsNoTracking()
            .FirstOrDefaultAsync(s => s.Id == request.CardStatusId, cancellationToken)
            ?? throw ValidationException.ForField("cardStatusId", StatusMissing);

        CardStateMachine.EnsureCanChange(card.CardStatus.Code, target.Code, CardActor.Admin);
        if (card.CardStatus.Code == CardStatusCodes.Blocked
            && (await BlockedByAdminAsync([card.Id], cancellationToken)).TryGetValue(card.Id, out var blockedBy))
        {
            if (blockedBy == AppRoles.SystemAdmin && currentUser.Role != AppRoles.SystemAdmin)
            {
                throw new ForbiddenException(BlockedBySystemAdmin);
            }

            if (target.Code == CardStatusCodes.Blocked)
            {
                throw new BusinessException(CardStateMachine.SameStatus);
            }
        }

        if (target.Code == CardStatusCodes.Closed && card.Balance > 0)
        {
            throw new BusinessException(CloseNeedsZeroBalance);
        }

        // Dužina se provjerava i poslije Trim, da razmaci ne prođu kao razlog u audit tragu
        var reason = (request.Reason ?? "").Trim();
        if (reason.Length < CardStatusChangeRequest.ReasonMinLength)
        {
            throw ValidationException.ForField("reason", CardStatusChangeRequest.ReasonLengthMessage);
        }

        return await ChangeAndSaveAsync(card, target.Code, CardActor.Admin, reason, reason, cancellationToken);
    }

    // Admin detalj bilo koje kartice. Historija statusa je u audit tragu, a transakcije u admin listi s filterom kartice
    public async Task<CardResponse> GetByIdAsync(int id, CancellationToken cancellationToken = default)
    {
        if (!await context.Cards.AnyAsync(c => c.Id == id, cancellationToken))
        {
            throw new NotFoundException(NotFound);
        }

        return await GetResponseAsync(id, cancellationToken);
    }

    // Worker: kartica kojoj je prošao zadnji dan važenja postaje istekla. Status, audit bez aktera, pauza naloga i
    // notifikacija su jedno snimanje. Vraća false kad nema šta da se promijeni: kartica još važi ili više nije u
    // statusu iz kojeg ističe, pa ista poruka dvaput ne pravi drugu notifikaciju.
    // Karticu koju je blokirao admin sistem ne dira: s istekle se balans može prebaciti, pa bi istek zaobišao blokadu.
    // Istekne kad je admin deblokira
    public async Task<bool> ExpireAsync(CardExpiryDue message, CancellationToken cancellationToken = default)
    {
        var card = await context.Cards.Include(c => c.CardStatus).Include(c => c.Currency)
            .FirstOrDefaultAsync(c => c.Id == message.CardId, cancellationToken);
        if (card is null || !IsPastExpiry(card)
            || !CardStateMachine.CanChange(card.CardStatus.Code, CardStatusCodes.Expired, CardActor.System))
        {
            logger.LogInformation("Kartica {CardId} ne ističe (ne postoji, još važi ili više nije u upotrebi), poruka {MessageId} se preskače.",
                message.CardId, message.MessageId);
            return false;
        }

        if (card.CardStatus.Code == CardStatusCodes.Blocked
            && (await BlockedByAdminAsync([card.Id], cancellationToken)).ContainsKey(card.Id))
        {
            logger.LogInformation("Karticu {CardId} je blokirao administrator, pa ističe tek poslije deblokade.", card.Id);
            return false;
        }

        var oldCode = await ApplyStatusAsync(card, CardStatusCodes.Expired, CardActor.System,
            "Kartici je prošao datum isteka.", cancellationToken);
        context.Notifications.Add(NotificationTemplates.CardExpired(card.UserId, card.Id, card.Last4Digits,
            card.Balance > 0 ? NotificationTemplates.Amount(card.Balance, card.Currency.Code) : null,
            // Pauza još nije snimljena, pa se čita iz ovog snimanja, a ne iz baze
            context.StandingOrders.Local.Any(o => o.SourceCardId == card.Id && o.Status == StandingOrderStatus.Paused))
            .ToNotification(message.MessageId));
        await SaveAsync(() => context.SaveChangesAsync(cancellationToken));

        logger.LogInformation("Kartica {CardId}: {OldStatus} → {NewStatus}, istekla {ExpiresAt}.", card.Id, oldCode,
            CardStatusCodes.Expired, card.ExpiresAt);
        return true;
    }

    // Admin blokira korisnika: njegove aktivne kartice postaju blokirane od strane admina, kao i one koje je korisnik sam
    // blokirao, pa ih poslije aktivacije računa ne može sam deblokirati ni prijaviti. Nalozi s njih se pauziraju. Ne snima
    // i ne šalje CardStatusChanged: pozivalac snima sve u jednoj transakciji, a korisnik o blokadi dobija jedan email.
    // Četiri upita bez obzira na broj kartica: kartice, ko je blokirao, status Blocked i nalozi svih kartica odjednom
    public async Task BlockCardsAsync(int userId, string reason, CancellationToken cancellationToken = default)
    {
        var cards = await context.Cards.Include(c => c.CardStatus)
            .Where(c => c.UserId == userId
                && (c.CardStatus.Code == CardStatusCodes.Active || c.CardStatus.Code == CardStatusCodes.Blocked))
            .ToListAsync(cancellationToken);
        var byAdmin = await BlockedByAdminAsync(
            [.. cards.Where(c => c.CardStatus.Code == CardStatusCodes.Blocked).Select(c => c.Id)], cancellationToken);
        cards.RemoveAll(c => c.CardStatus.Code == CardStatusCodes.Blocked && byAdmin.ContainsKey(c.Id));
        if (cards.Count == 0)
        {
            return;
        }

        var blocked = await StatusAsync(CardStatusCodes.Blocked, cancellationToken);
        foreach (var card in cards)
        {
            ApplyStatus(card, blocked, CardActor.Admin, reason);
        }

        await PauseStandingOrdersAsync([.. cards.Select(c => c.Id)], currentUser.UserId, cancellationToken);
    }

    // Korisnik vidi samo svoje kartice. Tuđa kartica daje isti odgovor kao nepostojeća, da se ne otkrije da postoji
    private async Task<Card> LoadOwnAsync(int id, CancellationToken cancellationToken)
    {
        var userId = currentUser.UserId;
        return await context.Cards.Include(c => c.CardStatus)
            .FirstOrDefaultAsync(c => c.Id == id && c.UserId == userId, cancellationToken)
            ?? throw new NotFoundException(NotFound);
    }

    private async Task<CardResponse> ChangeAndSaveAsync(Card card, string toCode, CardActor actor, string description,
        string? reason, CancellationToken cancellationToken)
    {
        var oldCode = await ApplyStatusAsync(card, toCode, actor, description, cancellationToken);
        await SaveAsync(() => context.SaveChangesAsync(cancellationToken));
        await PublishStatusChangedAsync(card, oldCode, reason, cancellationToken);
        return await GetResponseAsync(card.Id, cancellationToken);
    }

    // Prelaz jedne kartice s pauzom njenih naloga. Ne snima, da pozivalac snimi prelaz zajedno sa svojim izmjenama
    private async Task<string> ApplyStatusAsync(Card card, string toCode, CardActor actor, string description,
        CancellationToken cancellationToken)
    {
        var oldCode = ApplyStatus(card, await StatusAsync(toCode, cancellationToken), actor, description);
        if (oldCode == CardStatusCodes.Active)
        {
            await PauseStandingOrdersAsync([card.Id], ActorId(actor), cancellationToken);
        }

        return oldCode;
    }

    // Jedino mjesto koje mijenja status kartice: provjera prelaza, podrazumijevana kartica i audit. Kartica koja je
    // bila aktivna traži i pauzu naloga (PauseStandingOrdersAsync), koju pozivalac radi za sve svoje kartice odjednom
    private string ApplyStatus(Card card, CardStatus status, CardActor actor, string description)
    {
        var oldCode = card.CardStatus.Code;
        CardStateMachine.EnsureCanChange(oldCode, status.Code, actor);

        card.CardStatus = status;
        if (oldCode == status.Code)
        {
            // Preuzeta blokada ne mijenja nijednu kolonu, a upis mora provjeriti RowVersion: vlasnik je možda upravo
            // deblokirao karticu
            context.Entry(card).Property(c => c.CardStatusId).IsModified = true;
        }

        if (FinalStatuses.Contains(status.Code))
        {
            card.IsDefault = false;
        }

        // Blokiranje ima svoju akciju, jer se po njoj zna ko je karticu blokirao (vidi EnsureNotBlockedByAdminAsync)
        audit.Add(status.Code == CardStatusCodes.Blocked ? AuditActions.CardBlocked : AuditActions.CardStatusChanged,
            nameof(Card), card.Id, ActorId(actor), new { Status = oldCode }, new { Status = status.Code }, description);

        return oldCode;
    }

    // Istek radi Worker, u kojem nema prijavljenog korisnika, pa audit nema aktera
    private int? ActorId(CardActor actor) => actor == CardActor.System ? null : currentUser.UserId;

    // Kartica važi do kraja zadnjeg dana, po lokalnom kalendaru korisnika
    internal static bool IsPastExpiry(Card card) => card.ExpiresAt < NextRunCalculator.LocalDate(DateTime.UtcNow);

    // Nalog ne smije trošiti karticu koja nije aktivna (blokirana, izgubljena, ukradena, istekla, zatvorena). Pauzira se, a ne
    // obara, da ga korisnik nastavi kad deblokira karticu ili izmjenom odabere drugu. Deblokiranje ga ne nastavlja samo,
    // jer nastavak opet pomjera novac
    private async Task PauseStandingOrdersAsync(IReadOnlyCollection<int> cardIds, int? actorUserId,
        CancellationToken cancellationToken)
    {
        var orders = await context.StandingOrders
            .Where(o => cardIds.Contains(o.SourceCardId) && o.Status == StandingOrderStatus.Active)
            .ToListAsync(cancellationToken);

        foreach (var order in orders)
        {
            StandingOrderStateMachine.EnsureCanChange(order.Status, StandingOrderStatus.Paused);
            order.Status = StandingOrderStatus.Paused;
            order.NextExecutionAt = null;
            audit.Add(AuditActions.StandingOrderStatusChanged, nameof(StandingOrder), order.Id, actorUserId,
                new { Status = nameof(StandingOrderStatus.Active) }, new { Status = nameof(StandingOrderStatus.Paused) },
                "Trajni nalog je pauziran jer kartica više nije aktivna.");
        }

        if (orders.Count > 0)
        {
            logger.LogInformation("Kartice {CardIds} više nisu aktivne: pauzirano {Count} trajnih naloga.", cardIds, orders.Count);
        }
    }

    // Dva istovremena zahtjeva nad istom karticom: drugi naiđe na RowVersion, a dvije istovremene aktivacije na
    // jedinstvenu podrazumijevanu karticu. Oba slučaja dobijaju poruku umjesto greške servera
    private static async Task SaveAsync(Func<Task> save)
    {
        try
        {
            await save();
        }
        catch (DbUpdateException)
        {
            throw new BusinessException(Conflict);
        }
    }

    private async Task PublishCodeAsync(User user, Card card, string code, CancellationToken cancellationToken)
    {
        try
        {
            await publisher.PublishAsync(QueueNames.Email, AuthEmails.CardActivation(user, card, code), cancellationToken);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            logger.LogError(ex, "Kod za karticu {CardId} nije objavljen na red.", card.Id);
        }
    }

    // Prelaz je već snimljen, pa greška reda ne smije korisniku javiti da prelaz nije uspio. Ostaje u logu
    private async Task PublishStatusChangedAsync(Card card, string oldCode, string? reason, CancellationToken cancellationToken)
    {
        var message = new CardStatusChanged(Guid.NewGuid(), card.Id, oldCode, card.CardStatus.Code, currentUser.UserId, reason);
        try
        {
            await publisher.PublishAsync(QueueNames.CardStatus, message, cancellationToken);

            // Kartica je istekla dok je čekala kod ili bila blokirana. Zakazivač bi je našao tek sutra, a dotle bi radila
            if (card.CardStatus.Code == CardStatusCodes.Active && IsPastExpiry(card))
            {
                await publisher.PublishAsync(QueueNames.CardExpiryDue, new CardExpiryDue(Guid.NewGuid(), card.Id), cancellationToken);
            }
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            logger.LogError(ex, "Promjena statusa kartice {CardId} nije objavljena na red.", card.Id);
        }

        logger.LogInformation("Kartica {CardId}: {OldStatus} → {NewStatus}, promijenio korisnik {UserId}.",
            card.Id, oldCode, card.CardStatus.Code, currentUser.UserId);
    }

    // Korisnik ne može sam poništiti blokadu koju je postavio administrator
    private async Task EnsureNotBlockedByAdminAsync(int cardId, CancellationToken cancellationToken)
    {
        if ((await BlockedByAdminAsync([cardId], cancellationToken)).ContainsKey(cardId))
        {
            throw new BusinessException(BlockedByAdmin);
        }
    }

    // Ko je karticu blokirao zna samo audit trag, a odlučuje posljednje blokiranje svake kartice. Jedan upit
    // vrati sva blokiranja traženih kartica (ima ih malo po kartici), a posljednje po kartici se bira u memoriji.
    // Vraća samo kartice koje je blokirao administrator, s njegovom rolom
    private async Task<Dictionary<int, string>> BlockedByAdminAsync(IReadOnlyCollection<int> cardIds,
        CancellationToken cancellationToken)
    {
        var blocks = await context.AuditLogs.AsNoTracking()
            .Where(a => a.EntityType == nameof(Card) && a.Action == AuditActions.CardBlocked
                && cardIds.Contains(a.EntityId))
            .Select(a => new
            {
                a.EntityId,
                a.CreatedAt,
                a.Id,
                Role = a.ActorUser != null ? a.ActorUser.Role.Name : null,
            })
            .ToListAsync(cancellationToken);

        return blocks
            .GroupBy(b => b.EntityId)
            .Select(g => g.OrderByDescending(b => b.CreatedAt).ThenByDescending(b => b.Id).First())
            .Where(b => AppRoles.IsAdministrator(b.Role))
            .ToDictionary(b => b.EntityId, b => b.Role!);
    }

    // Oznaka blokade administratora za karticu i listu. Audit se čita samo za blokirane kartice, jednim upitom
    // po stranici
    private async Task<IReadOnlyList<CardResponse>> WithAdminBlockAsync(IReadOnlyList<CardResponse> cards,
        CancellationToken cancellationToken)
    {
        var blockedIds = cards.Where(c => c.CardStatusCode == CardStatusCodes.Blocked).Select(c => c.Id)
            .ToList();
        if (blockedIds.Count == 0)
        {
            return cards;
        }

        var byAdmin = await BlockedByAdminAsync(blockedIds, cancellationToken);
        return [.. cards.Select(c => byAdmin.TryGetValue(c.Id, out var role)
            ? c with { IsBlockedByAdmin = true, IsBlockedBySystemAdmin = role == AppRoles.SystemAdmin }
            : c)];
    }

    private Task<CardStatus> StatusAsync(string code, CancellationToken cancellationToken) =>
        context.CardStatuses.SingleAsync(s => s.Code == code, cancellationToken);

    private async Task<CardResponse> GetResponseAsync(int id, CancellationToken cancellationToken)
    {
        var card = await context.Cards.AsNoTracking().Where(c => c.Id == id).ProjectToType<CardResponse>()
            .SingleAsync(cancellationToken);
        return (await WithAdminBlockAsync([card], cancellationToken))[0];
    }

    // Admin filter: uz status i tip i vlasnik, a pretraga traži i po imenu vlasnika. Dijele ga admin lista i PDF
    // izvještaj stanja kartica, da izvještaj bude tačno prikazani skup liste
    internal static IQueryable<Card> AdminFilter(IQueryable<Card> query, AdminCardSearchObject search)
    {
        query = Filter(query, search);
        if (search.UserId is not null)
        {
            query = query.Where(c => c.UserId == search.UserId);
        }

        if (search.IsReported is { } reported)
        {
            query = query.Where(c =>
                (c.CardStatus.Code == CardStatusCodes.Lost || c.CardStatus.Code == CardStatusCodes.Stolen) == reported);
        }

        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            query = query.Where(c => (c.Name != null && c.Name.Contains(fts)) || c.Last4Digits.Contains(fts)
                || (c.User.FirstName + " " + c.User.LastName).Contains(fts) || c.User.Username.Contains(fts));
        }

        return query;
    }

    private static IQueryable<Card> Filter(IQueryable<Card> query, CardSearchObject search)
    {
        if (search.CardStatusId is not null)
        {
            query = query.Where(c => c.CardStatusId == search.CardStatusId);
        }

        if (search.CardTypeId is not null)
        {
            query = query.Where(c => c.CardTypeId == search.CardTypeId);
        }

        if (search.CurrencyId is not null)
        {
            query = query.Where(c => c.CurrencyId == search.CurrencyId);
        }

        // Admin pretraga ima i vlasnika, pa je njena pretraga posebno u GetAllAsync
        if (search is not AdminCardSearchObject && !string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            query = query.Where(c => (c.Name != null && c.Name.Contains(fts)) || c.Last4Digits.Contains(fts));
        }

        return query;
    }

    // Najnovija kartica je prva, pa se tek dodana kartica vidi na vrhu liste
    private static IOrderedQueryable<Card> Newest(IQueryable<Card> query) =>
        query.OrderByDescending(c => c.CreatedAt).ThenByDescending(c => c.Id);

    private async Task EnsureReferencesExistAsync(CardInsertRequest request, CancellationToken cancellationToken)
    {
        var errors = new Dictionary<string, string[]>();
        if (!await context.CardTypes.AnyAsync(t => t.Id == request.CardTypeId, cancellationToken))
        {
            errors["cardTypeId"] = [CardTypeMissing];
        }

        if (!await context.Currencies.AnyAsync(c => c.Id == request.CurrencyId, cancellationToken))
        {
            errors["currencyId"] = [CurrencyMissing];
        }

        if (errors.Count > 0)
        {
            throw new ValidationException(errors);
        }
    }

    // Provjera se ponavlja i ovdje, jer servis mogu zvati i testovi i drugi servisi bez validacije modela.
    // Iz broja se uzimaju samo mreža i zadnje 4 cifre, a sam broj se dalje ne prosljeđuje
    private static (CardNetwork Network, string Last4) ReadNumber(string number)
    {
        if (number.Length != CardNumber.Length || !number.All(char.IsAsciiDigit))
        {
            throw ValidationException.ForField("cardNumber", CardNumberAttribute.InvalidLength);
        }

        if (!CardNumber.IsValidLuhn(number))
        {
            throw ValidationException.ForField("cardNumber", CardNumberAttribute.InvalidNumber);
        }

        var network = CardNumber.DetectNetwork(number) ?? throw ValidationException.ForField("cardNumber", CardNumberAttribute.UnsupportedNetwork);
        return (network, number[^4..]);
    }

    // MM/GG znači da kartica važi do kraja tog mjeseca
    private static DateOnly ReadExpiry(string expiry)
    {
        if (expiry.Length != 5
            || !int.TryParse(expiry[..2], NumberStyles.None, CultureInfo.InvariantCulture, out var month)
            || !int.TryParse(expiry[3..], NumberStyles.None, CultureInfo.InvariantCulture, out var year)
            || month is < 1 or > 12)
        {
            throw ValidationException.ForField("expiry", "Datum isteka je u formatu MM/GG (npr. 08/29).");
        }

        year += 2000;
        var expiresAt = new DateOnly(year, month, DateTime.DaysInMonth(year, month));
        var today = NextRunCalculator.LocalDate(DateTime.UtcNow);
        if (expiresAt < today)
        {
            throw ValidationException.ForField("expiry", CardExpired);
        }

        if (expiresAt > today.AddYears(MaxExpiryYears))
        {
            throw ValidationException.ForField("expiry", ExpiryTooFar);
        }

        return expiresAt;
    }
}
