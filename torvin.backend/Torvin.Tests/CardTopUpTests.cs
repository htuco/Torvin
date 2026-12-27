using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Model.Messages;
using Torvin.Model.Requests;
using Torvin.Model.SearchObjects;
using Torvin.Model.Validation;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;
using Torvin.Services.Services;
using static Torvin.Tests.NotificationHandlerFixture;

namespace Torvin.Tests;

// Dopuna kartice koju radi admin: pravila, zapis, pogled vlasnika i notifikacija iz Workera. Istovremenost, rollback,
// promet i izvod su u CardTopUpSqlServerTests
public class CardTopUpTests
{
    private sealed class FixedCurrentUser(int userId) : ICurrentUserService
    {
        public int UserId { get; } = userId;
        public string Role => AppRoles.Admin;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private sealed record Setup(TorvinDbContext Context, User Admin, User Owner, Card Card, FakeMessagePublisher Publisher)
    {
        public TransactionService As(User user) => new(Context, new FixedCurrentUser(user.Id), Publisher,
            new AuditService(Context, new HttpContextAccessor()), NullLogger<TransactionService>.Instance);
    }

    private static async Task<Setup> NewAsync(string statusCode = CardStatusCodes.Active)
    {
        var context = await NewContextAsync();
        var admin = await TestUsers.AddAsync(context, "admin.dopuna", AppRoles.Admin);
        var owner = await TestUsers.AddAsync(context, "vlasnik", AppRoles.User);
        var card = await TestCards.AddAsync(context, owner, 20m, statusCode, last4: "8241");
        return new Setup(context, admin, owner, card, new FakeMessagePublisher());
    }

    private static CardTopUpRequest TopUp(decimal amount = 150.5m, string? reason = "Uplata na šalteru") =>
        new() { Amount = amount, Reason = reason };

    [Fact]
    public async Task TopUp_AddsMoney_RecordsTransactionAndAudit_AndPublishesEvent()
    {
        var setup = await NewAsync();

        var response = await setup.As(setup.Admin).TopUpAsync(setup.Card.Id, TopUp(reason: "  Uplata na šalteru "));

        Assert.Equal(170.5m, await setup.Context.Cards.AsNoTracking().Where(c => c.Id == setup.Card.Id)
            .Select(c => c.Balance).SingleAsync());
        var transaction = await setup.Context.Transactions.AsNoTracking().SingleAsync();
        Assert.Equal((setup.Owner.Id, setup.Owner.Id), (transaction.SenderUserId, transaction.ReceiverUserId));
        Assert.Null(transaction.SenderCardId);
        Assert.Equal(setup.Card.Id, transaction.ReceiverCardId);
        Assert.Equal("Uplata na šalteru", transaction.Note);
        Assert.Equal((TransactionTypeCodes.TopUp, TransactionStatusCodes.Completed),
            (response.TransactionTypeCode, response.TransactionStatusCode));

        var audit = await setup.Context.AuditLogs.AsNoTracking().SingleAsync();
        Assert.Equal((AuditActions.CardTopUp, setup.Admin.Id, transaction.Id), (audit.Action, audit.ActorUserId, audit.EntityId));
        Assert.Equal("""{"CardBalance":"20.00"}""", audit.OldValues);
        Assert.Equal("""{"CardBalance":"170.50"}""", audit.NewValues);
        Assert.Contains("Uplata na šalteru", audit.Description);

        var completed = Assert.IsType<TransactionCompleted>(Assert.Single(setup.Publisher.Published).Message);
        Assert.Equal((transaction.Id, 150.5m), (completed.TransactionId, completed.Amount));
    }

    [Theory]
    [InlineData(CardStatusCodes.Pending)]
    [InlineData(CardStatusCodes.Blocked)]
    [InlineData(CardStatusCodes.Lost)]
    [InlineData(CardStatusCodes.Stolen)]
    [InlineData(CardStatusCodes.Closed)]
    public async Task TopUp_OfInactiveCard_IsRejected(string statusCode)
    {
        var setup = await NewAsync(statusCode);

        var exception = await Assert.ThrowsAsync<BusinessException>(
            () => setup.As(setup.Admin).TopUpAsync(setup.Card.Id, TopUp()));

        Assert.Equal(TransactionService.CardNotActive("8241"), exception.Message);
        Assert.Equal(20m, setup.Card.Balance);
        Assert.False(await setup.Context.Transactions.AnyAsync());
        Assert.Empty(setup.Publisher.Published);
    }

    // Admin može deblokirati karticu korisnika čiji je račun i dalje blokiran
    [Fact]
    public async Task TopUp_OfActiveCardWhoseOwnerIsBlocked_IsRejected()
    {
        var setup = await NewAsync();
        setup.Owner.IsActive = false;
        await setup.Context.SaveChangesAsync();

        var exception = await Assert.ThrowsAsync<BusinessException>(
            () => setup.As(setup.Admin).TopUpAsync(setup.Card.Id, TopUp()));

        Assert.Equal(TransactionService.TopUpOwnerBlocked, exception.Message);
        Assert.False(await setup.Context.Transactions.AnyAsync());
    }

    [Fact]
    public async Task TopUp_WithInvalidAmountOrReason_AndMissingCard_AreRejected()
    {
        var setup = await NewAsync();
        var service = setup.As(setup.Admin);

        foreach (var amount in new[] { 0m, -5m, 10.005m, Money.MaxAmount + 1 })
        {
            var invalid = await Assert.ThrowsAsync<ValidationException>(() => service.TopUpAsync(setup.Card.Id, TopUp(amount)));
            Assert.Equal([Money.InvalidAmount], invalid.Errors["amount"]);
        }

        foreach (var reason in new[] { null, "", "       ", "  ab  " })
        {
            var invalid = await Assert.ThrowsAsync<ValidationException>(
                () => service.TopUpAsync(setup.Card.Id, TopUp(reason: reason)));
            Assert.Equal([CardTopUpRequest.ReasonLengthMessage], invalid.Errors["reason"]);
        }

        await Assert.ThrowsAsync<NotFoundException>(() => service.TopUpAsync(9999, TopUp()));
        Assert.False(await setup.Context.Transactions.AnyAsync());
    }

    // Vlasnik je upisan i kao pošiljalac, ali dopunu vidi samo kao priliv, i nije trošak kojem se dodjeljuje kategorija
    [Fact]
    public async Task Owner_SeesTopUpAsReceived_AndCannotCategorizeIt()
    {
        var setup = await NewAsync();
        var id = (await setup.As(setup.Admin).TopUpAsync(setup.Card.Id, TopUp())).Id;
        var owner = setup.As(setup.Owner);

        var received = await owner.GetMineAsync(new TransactionSearchObject { Direction = TransactionDirection.Received });
        var sent = await owner.GetMineAsync(new TransactionSearchObject { Direction = TransactionDirection.Sent });
        var detail = await owner.GetMineByIdAsync(id);

        Assert.Equal(id, Assert.Single(received.Items).Id);
        Assert.Empty(sent.Items);
        Assert.Equal((TransactionDirection.Received, "8241", null, "Uplata na šalteru"),
            (detail.Direction, detail.MyCardLast4Digits, detail.CounterpartyCardLast4Digits, detail.Note));
        var exception = await Assert.ThrowsAsync<BusinessException>(
            () => owner.SetCategoryAsync(id, new TransactionCategoryAssignRequest { TransactionCategoryId = 1 }));
        Assert.Equal(TransactionService.CategoryOnlyForPayments, exception.Message);
    }

    [Fact]
    public async Task SameMessageTwice_SendsOneNotificationWithReason()
    {
        var setup = await NewAsync();
        await setup.As(setup.Admin).TopUpAsync(setup.Card.Id, TopUp());
        var message = (TransactionCompleted)setup.Publisher.Published.Single().Message;
        var handler = TransactionHandler(setup.Context);

        Assert.True(await handler.HandleAsync(Body(message), message.MessageId.ToString(), default));
        Assert.True(await handler.HandleAsync(Body(message), message.MessageId.ToString(), default));

        var notification = await setup.Context.Notifications.AsNoTracking().SingleAsync();
        Assert.Equal((setup.Owner.Id, NotificationType.TransactionReceived, "Dopuna kartice"),
            (notification.UserId, notification.Type, notification.Title));
        Assert.Equal("Administrator je dodao 150,50 BAM na karticu •••• 8241. Razlog: Uplata na šalteru", notification.Message);
        Assert.Equal(message.TransactionId, notification.RelatedEntityId);
    }
}
