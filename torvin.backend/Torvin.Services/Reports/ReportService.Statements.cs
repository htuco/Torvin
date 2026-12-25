using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Database.Entities;
using Torvin.Services.Services;
using Torvin.Services.StandingOrders;

namespace Torvin.Services.Reports;

// PDF izvod korisnika (prijava §4.2): jedna njegova kartica za period. Historija balansa se ne čuva, pa se stanje
// računa unazad od trenutnog: sve što je kartici promijenilo balans su transakcije i štednja
public sealed partial class ReportService
{
    public const string StatementRangeInvalid = "Datum do ne može biti prije datuma od.";
    public const string StatementDateInFuture = "Datum do ne može biti u budućnosti.";
    public const string StatementDateTooOld = "Datum od ne može biti prije 01.01.2000.";
    public const string StatementBusy = "Stanje kartice se upravo mijenja. Pokušajte ponovo.";

    private static readonly DateOnly FirstStatementDay = new(2000, 1, 1);

    public static string StatementTooManyRows(int count) =>
        $"Izvod ima {ReportLayout.Count(count)} stavki, a najviše je {ReportLayout.Count(MaxRows)}. Suzite period.";

    public async Task<StatementPreviewResponse> GetStatementPreviewAsync(StatementSearchObject search,
        CancellationToken cancellationToken = default) =>
        (await BuildStatementAsync(search, cancellationToken)).Summary;

    public async Task<ReportFile> GetStatementPdfAsync(StatementSearchObject search,
        CancellationToken cancellationToken = default)
    {
        var statement = await BuildStatementAsync(search, cancellationToken);
        var content = ReportLayout.Generate(new StatementDocument(statement));
        logger.LogInformation("Korisnik {UserId} je napravio izvod kartice {CardId} sa {Count} stavki.",
            currentUser.UserId, search.CardId, statement.Rows.Count);
        return new ReportFile(content,
            $"izvod_{statement.Last4Digits}_{FileDate(search.From!.Value)}_{FileDate(search.To!.Value)}.pdf");
    }

    // Pregled i PDF čitaju isto, pa su im zbirovi isti. Svaka promjena balansa mijenja i red kartice u istoj DB
    // transakciji: ako je RowVersion isti prije i poslije čitanja, balans i redovi su iz istog stanja. Inače se čita
    // ponovo, bez zaključavanja kartice dok se izvod pravi
    internal async Task<Statement> BuildStatementAsync(StatementSearchObject search, CancellationToken cancellationToken)
    {
        var (from, to) = EnsureValidPeriod(search);
        var userId = currentUser.UserId;
        var cards = context.Cards.AsNoTracking().Where(c => c.Id == search.CardId && c.UserId == userId);

        for (var attempt = 0; attempt < 3; attempt++)
        {
            // Tuđa kartica daje isti odgovor kao nepostojeća
            var card = await cards
                .Select(c => new
                {
                    c.Id,
                    c.Name,
                    c.Last4Digits,
                    Currency = c.Currency.Code,
                    Owner = c.User.FirstName + " " + c.User.LastName,
                    c.User.Email,
                    c.Balance,
                    c.RowVersion,
                })
                .FirstOrDefaultAsync(cancellationToken)
                ?? throw new NotFoundException(CardService.NotFound);

            var start = LocalMidnightUtc(from);
            var end = LocalMidnightUtc(to.AddDays(1));
            var events = await StatementEventsAsync(card.Id, start, end, cancellationToken);
            var changedAfterPeriod = await NetChangeSinceAsync(card.Id, end, cancellationToken);

            var version = await cards.Select(c => c.RowVersion).FirstAsync(cancellationToken);
            if (!version.SequenceEqual(card.RowVersion))
            {
                continue;
            }

            var incoming = events.Where(e => e.Amount > 0).Sum(e => e.Amount);
            var outgoing = -events.Where(e => e.Amount < 0).Sum(e => e.Amount);
            var closing = card.Balance - changedAfterPeriod;
            var opening = closing - (incoming - outgoing);

            var balance = opening;
            var rows = events.Select(e => e with { BalanceAfter = balance += e.Amount }).ToList();
            var summary = new StatementPreviewResponse(rows.Count, card.Currency, incoming, outgoing,
                incoming - outgoing, opening, closing);

            var cardName = string.IsNullOrWhiteSpace(card.Name) ? "" : $"{card.Name} ";
            var header = new ReportHeader("Izvod transakcija",
                [
                    $"Vlasnik: {card.Owner} ({card.Email})",
                    $"Kartica: {cardName}•••• {card.Last4Digits} ({card.Currency})",
                    $"Period: {DisplayDate(from)} – {DisplayDate(to)}",
                ],
                TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow, NextRunCalculator.Zone), card.Owner);
            return new Statement(header, summary, rows, card.Last4Digits);
        }

        throw new BusinessException(StatementBusy);
    }

    // Neuspjela transakcija nije promijenila balans. Poništena jeste, a povrat je zasebna korekcija, pa ulaze obje
    private IQueryable<Transaction> BookedOn(int cardId) =>
        context.Transactions.AsNoTracking().Where(t => (t.SenderCardId == cardId || t.ReceiverCardId == cardId)
            && t.TransactionStatus.Code != TransactionStatusCodes.Failed);

    // Bez filtera mekog brisanja: pokreti obrisanog cilja štednje su i dalje promijenili balans
    private IQueryable<SavingsMovement> SavingsOn(int cardId) =>
        context.SavingsMovements.IgnoreQueryFilters().AsNoTracking().Where(m => m.CardId == cardId);

    private async Task<List<StatementRow>> StatementEventsAsync(int cardId, DateTime start, DateTime end,
        CancellationToken cancellationToken)
    {
        var transactions = BookedOn(cardId).Where(t => t.CreatedAt >= start && t.CreatedAt < end);
        var movements = SavingsOn(cardId).Where(m => m.CreatedAt >= start && m.CreatedAt < end);
        var count = await transactions.CountAsync(cancellationToken) + await movements.CountAsync(cancellationToken);
        if (count > MaxRows)
        {
            throw new BusinessException(StatementTooManyRows(count));
        }

        var rows = await transactions
            .Select(t => new
            {
                t.Id,
                t.CreatedAt,
                t.ReferenceNumber,
                Incoming = t.ReceiverCardId == cardId,
                TypeName = t.TransactionType.Name,
                TypeCode = t.TransactionType.Code,
                StatusCode = t.TransactionStatus.Code,
                StatusName = t.TransactionStatus.Name,
                Sender = t.SenderUser.FirstName + " " + t.SenderUser.LastName,
                Receiver = t.ReceiverUser.FirstName + " " + t.ReceiverUser.LastName,
                SenderLast4 = t.SenderCard!.Last4Digits,
                ReceiverLast4 = t.ReceiverCard!.Last4Digits,
                t.Amount,
            })
            .ToListAsync(cancellationToken);
        var savings = await movements
            .Select(m => new { m.Id, m.CreatedAt, m.Type, m.Amount, Goal = m.SavingsGoal.Name })
            .ToListAsync(cancellationToken);

        return
        [
            .. rows.Select(t =>
                {
                    // Kod prebacivanja balansa je druga strana moja druga kartica, a ne osoba
                    var other = t.TypeCode switch
                    {
                        TransactionTypeCodes.OwnCardTransfer => $"Kartica •••• {(t.Incoming ? t.SenderLast4 : t.ReceiverLast4)}",
                        TransactionTypeCodes.TopUp => TopUpSource,
                        _ => t.Incoming ? t.Sender : t.Receiver,
                    };
                    var description = t.StatusCode == TransactionStatusCodes.Reversed
                        ? $"{other} ({t.StatusName.ToLowerInvariant()})"
                        : other;
                    return (t.Id, Row: new StatementRow(t.CreatedAt, t.ReferenceNumber, description, t.TypeName,
                        t.Incoming ? t.Amount : -t.Amount, 0));
                })
                .Concat(savings.Select(m => (m.Id, Row: new StatementRow(m.CreatedAt, null, $"Cilj štednje: {m.Goal}",
                    m.Type == SavingsMovementType.Deposit ? "Uplata na štednju" : "Povlačenje sa štednje",
                    m.Type == SavingsMovementType.Deposit ? -m.Amount : m.Amount, 0))))
                .OrderBy(x => x.Row.CreatedAt)
                .ThenBy(x => x.Id)
                .Select(x => x.Row),
        ];
    }

    private async Task<decimal> NetChangeSinceAsync(int cardId, DateTime since, CancellationToken cancellationToken)
    {
        var transactions = await BookedOn(cardId)
            .Where(t => t.CreatedAt >= since)
            .SumAsync(t => t.ReceiverCardId == cardId ? t.Amount : -t.Amount, cancellationToken);
        var savings = await SavingsOn(cardId)
            .Where(m => m.CreatedAt >= since)
            .SumAsync(m => m.Type == SavingsMovementType.Deposit ? -m.Amount : m.Amount, cancellationToken);
        return transactions + savings;
    }

    private static (DateOnly From, DateOnly To) EnsureValidPeriod(StatementSearchObject search)
    {
        var from = search.From ?? throw ValidationException.ForField("from", StatementRangeInvalid);
        var to = search.To ?? throw ValidationException.ForField("to", StatementRangeInvalid);
        if (to < from)
        {
            throw ValidationException.ForField("to", StatementRangeInvalid);
        }

        if (from < FirstStatementDay)
        {
            throw ValidationException.ForField("from", StatementDateTooOld);
        }

        // Dan viška za uređaj u zoni ispred Sarajeva, kojem je oko ponoći već sutra
        if (to > NextRunCalculator.LocalDate(DateTime.UtcNow).AddDays(1))
        {
            throw ValidationException.ForField("to", StatementDateInFuture);
        }

        return (from, to);
    }

    private static DateTime LocalMidnightUtc(DateOnly day) =>
        TimeZoneInfo.ConvertTimeToUtc(day.ToDateTime(TimeOnly.MinValue, DateTimeKind.Unspecified), NextRunCalculator.Zone);
}
