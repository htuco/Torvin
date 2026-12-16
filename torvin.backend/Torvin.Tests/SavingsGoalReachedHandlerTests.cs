using Microsoft.EntityFrameworkCore;
using Torvin.Model.Constants;
using Torvin.Model.Enums;
using Torvin.Model.Messages;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using static Torvin.Tests.NotificationHandlerFixture;

namespace Torvin.Tests;

public class SavingsGoalReachedHandlerTests
{
    private static async Task<(TorvinDbContext Context, SavingsGoal Goal)> GoalAsync(bool achieved)
    {
        var context = await NewContextAsync();
        var owner = await TestUsers.AddAsync(context, "vlasnik", AppRoles.User);
        var goal = new SavingsGoal
        {
            UserId = owner.Id,
            Name = "Auto",
            TargetAmount = 8000m,
            CurrentAmount = achieved ? 8000m : 100m,
            CurrencyId = await context.Currencies.Where(c => c.Code == CurrencyCodes.BAM).Select(c => c.Id).SingleAsync(),
            AchievedAt = achieved ? DateTime.UtcNow : null,
        };
        context.SavingsGoals.Add(goal);
        await context.SaveChangesAsync();
        return (context, goal);
    }

    [Fact]
    public async Task ReachedGoal_NotifiesOwnerOnce()
    {
        var (context, goal) = await GoalAsync(achieved: true);
        var message = new SavingsGoalReached(Guid.NewGuid(), goal.Id);
        var handler = SavingsHandler(context);

        Assert.True(await handler.HandleAsync(Body(message), "id", default));
        Assert.True(await handler.HandleAsync(Body(message), "id", default));

        var notification = await context.Notifications.AsNoTracking().SingleAsync();
        Assert.Equal((goal.UserId, NotificationType.SavingsGoalReached, goal.Id),
            (notification.UserId, notification.Type, notification.RelatedEntityId));
        Assert.Equal("Cilj \"Auto\" je dostignut: 8.000,00 BAM.", notification.Message);
    }

    [Fact]
    public async Task MissingOrNotReachedGoal_AndInvalidJson_GoToDeadLetter()
    {
        var (context, goal) = await GoalAsync(achieved: false);
        var handler = SavingsHandler(context);

        Assert.False(await handler.HandleAsync(Body(new SavingsGoalReached(Guid.NewGuid(), goal.Id)), "id", default));
        Assert.False(await handler.HandleAsync(Body(new SavingsGoalReached(Guid.NewGuid(), 9999)), "id", default));
        Assert.False(await handler.HandleAsync(Invalid(), "id", default));
        Assert.False(await context.Notifications.AnyAsync());
    }

    // Korisnik je cilj ispraznio i obrisao prije obrade: poruka se potvrđuje, bez notifikacije i bez reda neisporučenih
    [Fact]
    public async Task DeletedGoal_IsAcknowledged_WithoutNotification()
    {
        var (context, goal) = await GoalAsync(achieved: true);
        goal.CurrentAmount = 0m;
        context.SavingsGoals.Remove(goal);
        await context.SaveChangesAsync();

        Assert.True(await SavingsHandler(context).HandleAsync(Body(new SavingsGoalReached(Guid.NewGuid(), goal.Id)), "id",
            default));
        Assert.False(await context.Notifications.AnyAsync());
    }
}
