using System.Globalization;
using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Assistant;
using Torvin.Services.Budgets;
using Torvin.Services.Configuration;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;
using Torvin.Services.StandingOrders;

namespace Torvin.Services.Services;

public interface IAssistantService
{
    Task<AssistantAnswerResponse> AskAsync(AssistantQuestionRequest request, CancellationToken cancellationToken = default);

    Task<PagedResult<ChatMessageResponse>> GetMineAsync(BaseSearchObject search,
        CancellationToken cancellationToken = default);

    Task CloseConversationAsync(CancellationToken cancellationToken = default);
}

public sealed class AssistantService(
    TorvinDbContext context,
    ICurrentUserService currentUser,
    IAiClient ai,
    AssistantGate gate,
    IOptions<AiOptions> options) : IAssistantService
{
    public const string Unavailable = "Asistent trenutno nije dostupan. Pokušajte kasnije.";
    public const string LimitReached = "Dostigli ste dnevni broj pitanja. Pokušajte sutra.";
    public const string Conflict = "Prethodno pitanje se još obrađuje. Pokušajte ponovo.";

    public const int CardsInContext = 10;
    public const int TransactionsInContext = 10;
    public const int HistoryInContext = 6;
    public const int RecipientsInContext = 10;

    public async Task<AssistantAnswerResponse> AskAsync(AssistantQuestionRequest request,
        CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        var question = request.Question.Trim();
        // Jedno pitanje po korisniku u obradi, inače paralelni zahtjevi preskoče dnevni broj
        using var turn = gate.TryEnter(userId) ?? throw new BusinessException(Conflict);
        // Dan počinje u lokalnu ponoć, ne u UTC
        var today = BudgetMath.StartOfDayUtc(NextRunCalculator.LocalDate(DateTime.UtcNow));
        var askedToday = await context.ChatMessages.CountAsync(m => m.Conversation.UserId == userId
            && m.Role == ChatMessageRole.User && m.CreatedAt >= today, cancellationToken);
        if (askedToday >= options.Value.DailyMessageLimit)
        {
            throw new BusinessException(LimitReached);
        }

        var conversation = await context.ChatConversations
            .FirstOrDefaultAsync(c => c.UserId == userId && c.ClosedAt == null, cancellationToken);

        string answer;
        IReadOnlyList<AssistantSource> sources = [];
        if (AssistantPrompt.AsksForAdvice(question))
        {
            answer = AssistantPrompt.Refusal;
        }
        else
        {
            var (data, used) = await BuildContextAsync(userId, question, cancellationToken);
            var messages = new List<AiMessage> { new("system", AssistantPrompt.System + "\n\n" + data) };
            if (conversation is not null)
            {
                messages.AddRange(await HistoryAsync(conversation.Id, cancellationToken));
            }

            messages.Add(new("user", question));
            // Bez tokena zahtjeva: poslano pitanje se broji i kad korisnik ne sačeka odgovor. Trajanje ograničava AiClient
            answer = await ai.CompleteAsync(messages, CancellationToken.None)
                ?? throw new BusinessException(Unavailable);
            sources = used;
        }

        // Pitanje i odgovor se snimaju zajedno i tek kad odgovor postoji, pa neuspjeh ne troši dnevni broj
        if (conversation is null)
        {
            conversation = new ChatConversation { UserId = userId };
            context.ChatConversations.Add(conversation);
        }

        var reply = new ChatMessage
        {
            Conversation = conversation,
            Role = ChatMessageRole.Assistant,
            Content = answer.Length > ChatMessage.MaxContentLength ? answer[..ChatMessage.MaxContentLength] : answer,
            Sources = sources.Count == 0 ? null : JsonSerializer.Serialize(sources),
        };
        context.ChatMessages.Add(new ChatMessage
        {
            Conversation = conversation,
            Role = ChatMessageRole.User,
            Content = question,
        });
        context.ChatMessages.Add(reply);

        await context.SaveChangesAsync(CancellationToken.None);

        return new AssistantAnswerResponse(reply.Content, sources, reply.CreatedAt);
    }

    // Poruke aktivnog razgovora, najnovije prve
    public async Task<PagedResult<ChatMessageResponse>> GetMineAsync(BaseSearchObject search,
        CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        var query = context.ChatMessages.AsNoTracking()
            .Where(m => m.Conversation.UserId == userId && m.Conversation.ClosedAt == null);
        if (!string.IsNullOrWhiteSpace(search.Fts))
        {
            var fts = search.Fts.Trim();
            query = query.Where(m => m.Content.Contains(fts));
        }

        var page = await query
            .OrderByDescending(m => m.CreatedAt).ThenByDescending(m => m.Id)
            .Select(m => new MessageRow(m.Role, m.Content, m.Sources, m.CreatedAt))
            .ToPagedResultAsync(search, cancellationToken);

        return new PagedResult<ChatMessageResponse>(
            [.. page.Items.Select(m => new ChatMessageResponse(m.Role, m.Content, ReadSources(m.Sources), m.CreatedAt))],
            page.TotalCount, page.Page, page.PageSize);
    }

    public async Task CloseConversationAsync(CancellationToken cancellationToken = default)
    {
        var userId = currentUser.UserId;
        // Zatvaranje dok pitanje čeka model bi odgovor upisalo u zatvoren razgovor
        using var turn = gate.TryEnter(userId) ?? throw new BusinessException(Conflict);
        var conversation = await context.ChatConversations
            .FirstOrDefaultAsync(c => c.UserId == userId && c.ClosedAt == null, cancellationToken);
        if (conversation is null)
        {
            return;
        }

        conversation.ClosedAt = DateTime.UtcNow;
        await context.SaveChangesAsync(cancellationToken);
    }

    private async Task<IReadOnlyList<AiMessage>> HistoryAsync(int conversationId, CancellationToken cancellationToken)
    {
        var latest = await context.ChatMessages.AsNoTracking()
            .Where(m => m.ConversationId == conversationId)
            .OrderByDescending(m => m.CreatedAt).ThenByDescending(m => m.Id)
            .Take(HistoryInContext)
            .Select(m => new { m.Role, m.Content })
            .ToListAsync(cancellationToken);
        latest.Reverse();
        return [.. latest.Select(m => new AiMessage(m.Role == ChatMessageRole.User ? "user" : "assistant", m.Content))];
    }

    // Modelu idu samo podaci prijavljenog korisnika i samo za temu pitanja. Bez imena drugih korisnika, napomena,
    // balansa i internih ID-eva
    private async Task<(string Data, IReadOnlyList<AssistantSource> Sources)> BuildContextAsync(int userId,
        string question, CancellationToken cancellationToken)
    {
        var sources = new List<AssistantSource>();
        if (AssistantPrompt.AsksAboutCards(question))
        {
            var cards = await context.Cards.AsNoTracking()
                .Where(c => c.UserId == userId)
                .OrderByDescending(c => c.CreatedAt)
                .Take(CardsInContext)
                .Select(c => new { c.Id, c.Last4Digits, Type = c.CardType.Name, Status = c.CardStatus.Name, c.Currency.Code })
                .ToListAsync(cancellationToken);
            sources.AddRange(cards.Select(c => new AssistantSource(AssistantSourceTypes.Card,
                $"•••• {c.Last4Digits}, {c.Type}, {c.Code.Trim()}, status {c.Status}", c.Id)));
        }

        if (AssistantPrompt.AsksAboutTransactions(question))
        {
            var transactions = await context.Transactions.AsNoTracking()
                .VisibleTo(userId)
                .OrderByDescending(t => t.CreatedAt).ThenByDescending(t => t.Id)
                .Take(TransactionsInContext)
                .Select(t => new
                {
                    t.Id,
                    t.CreatedAt,
                    Sent = t.SenderUserId == userId && t.TransactionType.Code != TransactionTypeCodes.TopUp,
                    t.Amount,
                    t.Currency.Code,
                    Type = t.TransactionType.Name,
                    Status = t.TransactionStatus.Name,
                    t.ReferenceNumber,
                })
                .ToListAsync(cancellationToken);
            var culture = CultureInfo.GetCultureInfo("bs-Latn-BA");
            sources.AddRange(transactions.Select(t => new AssistantSource(AssistantSourceTypes.Transaction,
                $"{NextRunCalculator.LocalDate(t.CreatedAt).ToString("dd.MM.yyyy", CultureInfo.InvariantCulture)}, {(t.Sent ? "poslano" : "primljeno")} "
                + $"{t.Amount.ToString("N2", culture)} {t.Code.Trim()}, {t.Type}, status {t.Status}, referenca {t.ReferenceNumber}", t.Id)));
        }

        var lines = sources.Select(s => $"- {s.Type}: {s.Description}").ToList();
        if (AssistantPrompt.AsksAboutRecipients(question))
        {
            // Modelu ide samo broj. Ko su primaoci zna aplikacija, po ID-u zapisa s vlastite liste
            var mine = context.FavoriteRecipients.AsNoTracking().Where(f => f.UserId == userId);
            var total = await mine.CountAsync(cancellationToken);
            var favorites = await mine
                .OrderBy(f => f.RecipientUser.LastName).ThenBy(f => f.RecipientUser.FirstName).ThenBy(f => f.Id)
                .Take(RecipientsInContext)
                .Select(f => f.Id)
                .ToListAsync(cancellationToken);
            sources.AddRange(favorites.Select(id =>
                new AssistantSource(AssistantSourceTypes.Recipient, "Omiljeni primalac", id)));
            lines.Add(total == 0
                ? "- Korisnik nema omiljenih primalaca. Dodaju se iz detalja transakcije."
                : $"- Broj omiljenih primalaca korisnika: {total}. Aplikacija ispod odgovora prikazuje njih {favorites.Count}.");
        }

        var data = lines.Count == 0
            ? "Za ovo pitanje nema podataka korisnika."
            : "Podaci prijavljenog korisnika:\n" + string.Join("\n", lines);
        return (data, sources);
    }

    private static IReadOnlyList<AssistantSource> ReadSources(string? json) =>
        json is null ? [] : JsonSerializer.Deserialize<List<AssistantSource>>(json) ?? [];

    private sealed record MessageRow(ChatMessageRole Role, string Content, string? Sources, DateTime CreatedAt);
}
