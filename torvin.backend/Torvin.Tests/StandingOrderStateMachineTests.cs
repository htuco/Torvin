using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Services.StateMachines;

namespace Torvin.Tests;

public class StandingOrderStateMachineTests
{
    public static TheoryData<StandingOrderStatus, StandingOrderStatus> Allowed => new()
    {
        { StandingOrderStatus.Active, StandingOrderStatus.Paused },
        { StandingOrderStatus.Paused, StandingOrderStatus.Active },
        { StandingOrderStatus.Active, StandingOrderStatus.Cancelled },
        { StandingOrderStatus.Paused, StandingOrderStatus.Cancelled },
        { StandingOrderStatus.Active, StandingOrderStatus.Completed },
        { StandingOrderStatus.Active, StandingOrderStatus.Failed },
    };

    public static TheoryData<StandingOrderStatus, StandingOrderStatus, string> Forbidden => new()
    {
        { StandingOrderStatus.Active, StandingOrderStatus.Active, StandingOrderStateMachine.SameStatus },
        { StandingOrderStatus.Paused, StandingOrderStatus.Paused, StandingOrderStateMachine.SameStatus },
        { StandingOrderStatus.Cancelled, StandingOrderStatus.Active, StandingOrderStateMachine.CancelledIsFinal },
        { StandingOrderStatus.Cancelled, StandingOrderStatus.Paused, StandingOrderStateMachine.CancelledIsFinal },
        { StandingOrderStatus.Completed, StandingOrderStatus.Active, StandingOrderStateMachine.CompletedIsFinal },
        { StandingOrderStatus.Completed, StandingOrderStatus.Cancelled, StandingOrderStateMachine.CompletedIsFinal },
        { StandingOrderStatus.Failed, StandingOrderStatus.Active, StandingOrderStateMachine.FailedIsFinal },
        { StandingOrderStatus.Failed, StandingOrderStatus.Cancelled, StandingOrderStateMachine.FailedIsFinal },
        { StandingOrderStatus.Paused, StandingOrderStatus.Completed, StandingOrderStateMachine.NotAllowed },
        { StandingOrderStatus.Paused, StandingOrderStatus.Failed, StandingOrderStateMachine.NotAllowed },
    };

    [Theory]
    [MemberData(nameof(Allowed))]
    public void AllowedTransition_Passes(StandingOrderStatus from, StandingOrderStatus to)
    {
        Assert.True(StandingOrderStateMachine.CanChange(from, to));
        StandingOrderStateMachine.EnsureCanChange(from, to);
    }

    [Theory]
    [MemberData(nameof(Forbidden))]
    public void ForbiddenTransition_ThrowsWithReason(StandingOrderStatus from, StandingOrderStatus to, string message)
    {
        var exception = Assert.Throws<BusinessException>(() => StandingOrderStateMachine.EnsureCanChange(from, to));

        Assert.False(StandingOrderStateMachine.CanChange(from, to));
        Assert.Equal(message, exception.Message);
    }

    // Tabela je tačno onih šest prelaza: svaki drugi par statusa je zabranjen
    [Fact]
    public void OnlyListedTransitions_AreAllowed()
    {
        var allowed = Allowed.Select(row => ((StandingOrderStatus)row[0], (StandingOrderStatus)row[1])).ToHashSet();

        foreach (var from in Enum.GetValues<StandingOrderStatus>())
        {
            foreach (var to in Enum.GetValues<StandingOrderStatus>())
            {
                Assert.Equal(allowed.Contains((from, to)), StandingOrderStateMachine.CanChange(from, to));
            }
        }
    }

    [Theory]
    [InlineData(StandingOrderStatus.Active, true)]
    [InlineData(StandingOrderStatus.Paused, true)]
    [InlineData(StandingOrderStatus.Cancelled, false)]
    [InlineData(StandingOrderStatus.Completed, false)]
    [InlineData(StandingOrderStatus.Failed, false)]
    public void CanEdit_OnlyActiveOrPaused(StandingOrderStatus status, bool expected)
    {
        Assert.Equal(expected, StandingOrderStateMachine.CanEdit(status));
        if (!expected)
        {
            var exception = Assert.Throws<BusinessException>(() => StandingOrderStateMachine.EnsureCanEdit(status));
            Assert.Equal(StandingOrderStateMachine.EditNotAllowed, exception.Message);
        }
    }
}
