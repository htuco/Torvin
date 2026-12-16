using Microsoft.AspNetCore.Http;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Torvin.Model.Constants;
using Torvin.Model.Exceptions;
using Torvin.Services.Database;
using Torvin.Services.Database.Entities;
using Torvin.Services.Security;
using Torvin.Services.Services;

namespace Torvin.Tests;

// Uplata na cilj nad pravim SQL Serverom: sve ili ništa i dvije istovremene uplate. Drugu pokreće interceptor tačno
// prije snimanja prve, pa obje pročitaju isto stanje
[Collection(SqlServerCollection.Name)]
[Trait("Category", "SqlServer")]
public class SavingsGoalSqlServerTests(SqlServerFixture database)
{
    private sealed class FixedCurrentUser(int userId) : ICurrentUserService
    {
        public int UserId { get; } = userId;
        public string Role => AppRoles.User;
        public string TokenId => "test";
        public DateTime TokenExpiresAt => DateTime.UtcNow.AddHours(1);
    }

    private static SavingsGoalService Service(TorvinDbContext context, User user) =>
        new(context, new FixedCurrentUser(user.Id), new FakeMessagePublisher(),
            new AuditService(context, new HttpContextAccessor()), NullLogger<SavingsGoalService>.Instance);

    private async Task<(User Owner, Card First, Card Second, int GoalId)> SetupAsync()
    {
        await using var context = database.CreateContext();
        var owner = await TestUsers.AddAsync(context, $"sav.{Guid.NewGuid():N}"[..30], AppRoles.User);
        var first = await TestCards.AddAsync(context, owner, 100m, isDefault: true, last4: "1111");
        var second = await TestCards.AddAsync(context, owner, 100m, last4: "2222");
        var goal = new SavingsGoal { UserId = owner.Id, Name = "Auto", TargetAmount = 1000m, CurrencyId = first.CurrencyId };
        context.SavingsGoals.Add(goal);
        await context.SaveChangesAsync();
        return (owner, first, second, goal.Id);
    }

    private async Task<(decimal Goal, decimal First, decimal Second, int Movements)> StateAsync(int goalId, Card first,
        Card second)
    {
        await using var context = database.CreateContext();
        return (await context.SavingsGoals.Where(g => g.Id == goalId).Select(g => g.CurrentAmount).SingleAsync(),
            await context.Cards.Where(c => c.Id == first.Id).Select(c => c.Balance).SingleAsync(),
            await context.Cards.Where(c => c.Id == second.Id).Select(c => c.Balance).SingleAsync(),
            await context.SavingsMovements.CountAsync(m => m.SavingsGoalId == goalId));
    }

    // Dvije uplate na isti cilj s različitih kartica: bez tokena na stanju cilja druga bi prepisala prvu (izgubljenih 30)
    [Fact]
    public async Task TwoDepositsToSameGoal_SecondGetsConflict()
    {
        var (owner, first, second, goalId) = await SetupAsync();
        var competing = new BeforeFirstSave(async () =>
        {
            await using var other = database.CreateContext();
            await Service(other, owner).DepositAsync(goalId, new() { CardId = second.Id, Amount = 30m });
        });

        await using var context = database.CreateContext(competing);
        var exception = await Assert.ThrowsAsync<BusinessException>(() =>
            Service(context, owner).DepositAsync(goalId, new() { CardId = first.Id, Amount = 50m }));

        Assert.Equal(SavingsGoalService.Conflict, exception.Message);
        Assert.Equal((30m, 100m, 70m, 1), await StateAsync(goalId, first, second));
    }

    // Dvije uplate s iste kartice: zajedno bi tražile 140 od 100
    [Fact]
    public async Task TwoDepositsFromSameCard_OnlyOneSpendsTheBalance()
    {
        var (owner, first, second, goalId) = await SetupAsync();
        var competing = new BeforeFirstSave(async () =>
        {
            await using var other = database.CreateContext();
            await Service(other, owner).DepositAsync(goalId, new() { CardId = first.Id, Amount = 70m });
        });

        await using var context = database.CreateContext(competing);
        await Assert.ThrowsAsync<BusinessException>(() =>
            Service(context, owner).DepositAsync(goalId, new() { CardId = first.Id, Amount = 70m }));

        Assert.Equal((70m, 30m, 100m, 1), await StateAsync(goalId, first, second));
    }

    // Brisanje praznog cilja između čitanja i snimanja uplate: uplata ne smije ostaviti novac na obrisanom cilju
    [Fact]
    public async Task DeleteDuringDeposit_DepositGetsConflict_AndCardKeepsMoney()
    {
        var (owner, first, second, goalId) = await SetupAsync();
        var competing = new BeforeFirstSave(async () =>
        {
            await using var other = database.CreateContext();
            await Service(other, owner).DeleteAsync(goalId);
        });

        await using var context = database.CreateContext(competing);
        var exception = await Assert.ThrowsAsync<BusinessException>(() =>
            Service(context, owner).DepositAsync(goalId, new() { CardId = first.Id, Amount = 50m }));

        Assert.Equal(SavingsGoalService.Conflict, exception.Message);
        await using var check = database.CreateContext();
        Assert.Equal(100m, await check.Cards.Where(c => c.Id == first.Id).Select(c => c.Balance).SingleAsync());
        Assert.True(await check.SavingsGoals.IgnoreQueryFilters().AnyAsync(g => g.Id == goalId && g.IsDeleted
            && g.CurrentAmount == 0m));
    }
}
