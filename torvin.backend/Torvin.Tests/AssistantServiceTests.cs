using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Model.Requests;
using Torvin.Model.SearchObjects;
using Torvin.Services.Assistant;
using Torvin.Services.Configuration;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;
using Torvin.Services.Services;

namespace Torvin.Tests;

public class AssistantServiceTests
{
    private sealed class TestCurrentUser(int userId) : ICurrentUserService
    {
        public int UserId { get; } = userId;
        public string Role => AppRoles.User;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private sealed class FakeAiClient : IAiClient
    {
        public List<IReadOnlyList<AiMessage>> Calls { get; } = [];
        public string? Answer { get; set; } = "Odgovor.";
        public TaskCompletionSource? Hold { get; set; }

        public async Task<string?> CompleteAsync(IReadOnlyList<AiMessage> messages,
            CancellationToken cancellationToken = default)
        {
            Calls.Add(messages);
            await (Hold?.Task ?? Task.CompletedTask);
            return Answer;
        }
    }

    private sealed record Setup(TorvinDbContext Context, User Me, User Other, FakeAiClient Ai)
    {
        private readonly AssistantGate _gate = new();

        public AssistantService Service(User? user = null, int limit = 20) =>
            new(Context, new TestCurrentUser((user ?? Me).Id), Ai, _gate,
                Options.Create(new AiOptions { DailyMessageLimit = limit }));
    }

    private static async Task<Setup> NewAsync()
    {
        var context = new TorvinDbContext(TestDatabase.CreateOptions());
        await context.Database.EnsureCreatedAsync();
        var me = await TestUsers.AddAsync(context, "ja.asistent", AppRoles.User);
        var other = await TestUsers.AddAsync(context, "drugi.asistent", AppRoles.User);
        await TestCards.AddAsync(context, me, 731.45m, last4: "1111");
        await TestCards.AddAsync(context, other, 999m, last4: "2222");
        return new Setup(context, me, other, new FakeAiClient());
    }

    private static AssistantQuestionRequest Ask(string question) => new() { Question = question };

    [Fact]
    public async Task Context_ContainsOnlyMyData_WithoutNamesBalanceOrFullNumbers()
    {
        var setup = await NewAsync();

        var answer = await setup.Service().AskAsync(Ask("Koji je status moje kartice?"));

        var system = setup.Ai.Calls.Single()[0].Content;
        Assert.Contains("•••• 1111", system);
        Assert.DoesNotContain("2222", system);
        Assert.DoesNotContain("731", system);
        Assert.DoesNotContain(setup.Other.LastName, system);
        var source = Assert.Single(answer.Sources);
        Assert.Equal("Kartica", source.Type);
        Assert.Contains("•••• 1111", source.Description);
        // Id vodi na vlastiti zapis, a modelu se ne šalje
        Assert.Equal((await setup.Context.Cards.SingleAsync(c => c.UserId == setup.Me.Id)).Id, source.Id);
        Assert.Contains($"- Kartica: {source.Description}", system);
        Assert.EndsWith(source.Description, system);
    }

    [Fact]
    public async Task TransactionContext_HasMineOnly_WithoutFailedIncoming()
    {
        var setup = await NewAsync();
        var mine = await setup.Context.Cards.SingleAsync(c => c.UserId == setup.Me.Id);
        var theirs = await setup.Context.Cards.SingleAsync(c => c.UserId == setup.Other.Id);
        var third = await TestUsers.AddAsync(setup.Context, "treci.asistent", AppRoles.User);
        var thirdCard = await TestCards.AddAsync(setup.Context, third, 100m, last4: "3333");
        await TestTransactions.AddAsync(setup.Context, theirs, mine, 11.11m);
        await TestTransactions.AddAsync(setup.Context, theirs, mine, 22.22m, statusCode: TransactionStatusCodes.Failed);
        await TestTransactions.AddAsync(setup.Context, mine, theirs, 33.33m, statusCode: TransactionStatusCodes.Failed);
        await TestTransactions.AddAsync(setup.Context, theirs, thirdCard, 44.44m);

        var answer = await setup.Service().AskAsync(Ask("Koje su mi zadnje transakcije?"));

        var system = setup.Ai.Calls.Single()[0].Content;
        Assert.Contains("11,11", system);
        Assert.Contains("33,33", system);
        Assert.DoesNotContain("22,22", system);
        Assert.DoesNotContain("44,44", system);
        Assert.DoesNotContain(setup.Other.LastName, system);
        Assert.Equal(2, answer.Sources.Count);
        var visible = await setup.Context.Transactions
            .Where(t => t.Amount == 11.11m || t.Amount == 33.33m)
            .Select(t => (int?)t.Id)
            .ToListAsync();
        Assert.Equal(visible.Order(), answer.Sources.Select(s => s.Id).Order());
    }

    // Vlasnik je na dopuni upisan i kao pošiljalac, a model ne smije reći da je novac poslao
    [Fact]
    public async Task TransactionContext_DescribesTopUpAsReceived()
    {
        var setup = await NewAsync();
        var mine = await setup.Context.Cards.SingleAsync(c => c.UserId == setup.Me.Id);
        await TestTransactions.AddAsync(setup.Context, mine, mine, 55.55m, TransactionTypeCodes.TopUp);

        var answer = await setup.Service().AskAsync(Ask("Koje su mi zadnje transakcije?"));

        Assert.Contains("primljeno 55,55 BAM, Dopuna", Assert.Single(answer.Sources).Description);
    }

    [Fact]
    public async Task FavoriteRecipients_AreSourcesOfMineOnly_AndNamesStayOutOfTheModel()
    {
        var setup = await NewAsync();
        var third = await TestUsers.AddAsync(setup.Context, "treci.asistent", AppRoles.User);
        var mine = new FavoriteRecipient { UserId = setup.Me.Id, RecipientUserId = setup.Other.Id, Nickname = "Komšija" };
        setup.Context.FavoriteRecipients.AddRange(mine,
            new FavoriteRecipient { UserId = setup.Other.Id, RecipientUserId = third.Id });
        await setup.Context.SaveChangesAsync();

        var answer = await setup.Service().AskAsync(Ask("Ko su mi omiljeni kontakti?"));

        var source = Assert.Single(answer.Sources);
        Assert.Equal(AssistantSourceTypes.Recipient, source.Type);
        Assert.Equal(mine.Id, source.Id);
        var system = setup.Ai.Calls.Single()[0].Content;
        Assert.Contains("primalaca korisnika: 1.", system);
        Assert.DoesNotContain("Komšija", system);
        Assert.DoesNotContain(setup.Other.LastName, system);
        Assert.DoesNotContain(setup.Other.Username, system);
    }

    [Fact]
    public async Task FavoriteRecipients_OverTheLimit_TellTheModelTheRealNumber()
    {
        var setup = await NewAsync();
        for (var i = 0; i <= AssistantService.RecipientsInContext; i++)
        {
            var user = await TestUsers.AddAsync(setup.Context, $"primalac{i}.asistent", AppRoles.User);
            setup.Context.FavoriteRecipients.Add(new FavoriteRecipient { UserId = setup.Me.Id, RecipientUserId = user.Id });
        }

        await setup.Context.SaveChangesAsync();

        var answer = await setup.Service().AskAsync(Ask("Ko su mi omiljeni?"));

        Assert.Equal(AssistantService.RecipientsInContext, answer.Sources.Count);
        var system = setup.Ai.Calls.Single()[0].Content;
        Assert.Contains($"primalaca korisnika: {AssistantService.RecipientsInContext + 1}.", system);
    }

    [Theory]
    [InlineData("Ko su mi omiljeni?", true)]
    [InlineData("Prikaži moje kontakte", true)]
    [InlineData("Kojim primaocima šaljem novac?", true)]
    [InlineData("Kako da kontaktiram podršku?", false)]
    [InlineData("Koji je kontakt podrške?", false)]
    [InlineData("Da li je primalac dobio novac?", false)]
    [InlineData("Kako da blokiram karticu?", false)]
    public void RecipientTopic(string question, bool expected) =>
        Assert.Equal(expected, AssistantPrompt.AsksAboutRecipients(question));

    [Theory]
    [InlineData("Zašto mi prenos nije prošao?")]
    [InlineData("Gdje je moje plaćanje?")]
    public void TransactionTopic_CoversTransferWords(string question) =>
        Assert.True(AssistantPrompt.AsksAboutTransactions(question));

    [Theory]
    [InlineData("U šta da uložim pare?", true)]
    [InlineData("Da li da uzmem kredit?", true)]
    [InlineData("Kako da blokiram kreditnu karticu?", false)]
    [InlineData("Kako da uložim prigovor na transakciju?", false)]
    [InlineData("Kako da uložim u cilj štednje?", false)]
    public void AdviceFilter_RefusesOnlyAdvice(string question, bool refused) =>
        Assert.Equal(refused, AssistantPrompt.AsksForAdvice(question));

    [Fact]
    public async Task SecondQuestion_WhileFirstIsRunning_IsRejected()
    {
        var setup = await NewAsync();
        setup.Ai.Hold = new TaskCompletionSource();
        var first = setup.Service().AskAsync(Ask("Prvo"));

        var exception = await Assert.ThrowsAsync<BusinessException>(() => setup.Service().AskAsync(Ask("Drugo")));
        await Assert.ThrowsAsync<BusinessException>(() => setup.Service().CloseConversationAsync());
        setup.Ai.Hold.SetResult();
        await first;

        Assert.Equal(AssistantService.Conflict, exception.Message);
        Assert.Equal(2, await setup.Context.ChatMessages.CountAsync());
    }

    [Fact]
    public async Task QuestionWithoutTopic_SendsNoUserData()
    {
        var setup = await NewAsync();

        var answer = await setup.Service().AskAsync(Ask("Kako da promijenim lozinku?"));

        Assert.DoesNotContain("1111", setup.Ai.Calls.Single()[0].Content);
        Assert.Empty(answer.Sources);
    }

    [Fact]
    public async Task InvestmentQuestion_IsRefused_WithoutCallingAi()
    {
        var setup = await NewAsync();

        var answer = await setup.Service().AskAsync(Ask("U koje dionice da ulažem?"));

        Assert.Equal(AssistantPrompt.Refusal, answer.Answer);
        Assert.Empty(setup.Ai.Calls);
    }

    [Fact]
    public async Task UnavailableAi_ThrowsMessage_AndSavesNothing()
    {
        var setup = await NewAsync();
        setup.Ai.Answer = null;

        var exception = await Assert.ThrowsAsync<BusinessException>(() => setup.Service().AskAsync(Ask("Zdravo")));

        Assert.Equal(AssistantService.Unavailable, exception.Message);
        Assert.Empty(await setup.Context.ChatMessages.ToListAsync());
    }

    [Fact]
    public async Task History_IsPagedNewestFirst_FilteredAndOnlyMine()
    {
        var setup = await NewAsync();
        await setup.Service().AskAsync(Ask("Prvo pitanje"));
        await setup.Service(setup.Other).AskAsync(Ask("Tuđe pitanje"));

        var mine = await setup.Service().GetMineAsync(new BaseSearchObject());
        var found = await setup.Service().GetMineAsync(new BaseSearchObject { Fts = "Prvo" });

        Assert.Equal([ChatMessageRole.Assistant, ChatMessageRole.User], mine.Items.Select(m => m.Role));
        Assert.DoesNotContain(mine.Items, m => m.Content == "Tuđe pitanje");
        Assert.Equal("Prvo pitanje", Assert.Single(found.Items).Content);
    }

    [Fact]
    public async Task NextQuestion_SendsHistory_AndNewConversationStartsEmpty()
    {
        var setup = await NewAsync();
        await setup.Service().AskAsync(Ask("Prvo pitanje"));
        await setup.Service().AskAsync(Ask("Drugo pitanje"));

        Assert.Equal(["system", "user", "assistant", "user"], setup.Ai.Calls[1].Select(m => m.Role));

        await setup.Service().CloseConversationAsync();
        Assert.Empty((await setup.Service().GetMineAsync(new BaseSearchObject())).Items);
        await setup.Service().AskAsync(Ask("Treće pitanje"));

        Assert.Equal(["system", "user"], setup.Ai.Calls[2].Select(m => m.Role));
        Assert.Equal(6, await setup.Context.ChatMessages.CountAsync());
    }

    [Fact]
    public async Task DailyLimit_CountsMyQuestionsAcrossConversations()
    {
        var setup = await NewAsync();
        await setup.Service(limit: 1).AskAsync(Ask("Prvo"));
        await setup.Service().CloseConversationAsync();

        var exception = await Assert.ThrowsAsync<BusinessException>(() => setup.Service(limit: 1).AskAsync(Ask("Drugo")));

        Assert.Equal(AssistantService.LimitReached, exception.Message);
        await setup.Service(setup.Other, limit: 1).AskAsync(Ask("Moje prvo"));
    }
}
