using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Services.StateMachines;

namespace Torvin.Tests;

public class ReversalRequestStateMachineTests
{
    public static TheoryData<ReversalRequestStatus, ReversalRequestStatus, ReversalActor> Allowed => new()
    {
        { ReversalRequestStatus.Pending, ReversalRequestStatus.Approved, ReversalActor.Admin },
        { ReversalRequestStatus.Pending, ReversalRequestStatus.Rejected, ReversalActor.Admin },
        { ReversalRequestStatus.Pending, ReversalRequestStatus.Cancelled, ReversalActor.Requester },
    };

    public static TheoryData<ReversalRequestStatus, ReversalRequestStatus, ReversalActor, string> Forbidden => new()
    {
        { ReversalRequestStatus.Approved, ReversalRequestStatus.Approved, ReversalActor.Admin, ReversalRequestStateMachine.SameStatus },
        { ReversalRequestStatus.Pending, ReversalRequestStatus.Pending, ReversalActor.Requester, ReversalRequestStateMachine.SameStatus },
        { ReversalRequestStatus.Approved, ReversalRequestStatus.Rejected, ReversalActor.Admin, ReversalRequestStateMachine.ApprovedIsFinal },
        { ReversalRequestStatus.Approved, ReversalRequestStatus.Cancelled, ReversalActor.Requester, ReversalRequestStateMachine.ApprovedIsFinal },
        { ReversalRequestStatus.Rejected, ReversalRequestStatus.Approved, ReversalActor.Admin, ReversalRequestStateMachine.RejectedIsFinal },
        { ReversalRequestStatus.Rejected, ReversalRequestStatus.Cancelled, ReversalActor.Requester, ReversalRequestStateMachine.RejectedIsFinal },
        { ReversalRequestStatus.Cancelled, ReversalRequestStatus.Approved, ReversalActor.Admin, ReversalRequestStateMachine.CancelledIsFinal },
        { ReversalRequestStatus.Cancelled, ReversalRequestStatus.Pending, ReversalActor.Requester, ReversalRequestStateMachine.CancelledIsFinal },
        { ReversalRequestStatus.Pending, ReversalRequestStatus.Cancelled, ReversalActor.Admin, ReversalRequestStateMachine.OnlyRequesterCancels },
        { ReversalRequestStatus.Pending, ReversalRequestStatus.Approved, ReversalActor.Requester, ReversalRequestStateMachine.OnlyAdminDecides },
        { ReversalRequestStatus.Pending, ReversalRequestStatus.Rejected, ReversalActor.Requester, ReversalRequestStateMachine.OnlyAdminDecides },
    };

    [Theory]
    [MemberData(nameof(Allowed))]
    public void AllowedTransition_Passes(ReversalRequestStatus from, ReversalRequestStatus to, ReversalActor actor)
    {
        Assert.True(ReversalRequestStateMachine.CanChange(from, to, actor));
        ReversalRequestStateMachine.EnsureCanChange(from, to, actor);
    }

    [Theory]
    [MemberData(nameof(Forbidden))]
    public void ForbiddenTransition_ThrowsWithReason(ReversalRequestStatus from, ReversalRequestStatus to,
        ReversalActor actor, string message)
    {
        var exception = Assert.Throws<BusinessException>(() => ReversalRequestStateMachine.EnsureCanChange(from, to, actor));

        Assert.False(ReversalRequestStateMachine.CanChange(from, to, actor));
        Assert.Equal(message, exception.Message);
    }

    // Tabela je tačno ona tri prelaza: svaki drugi par statusa i aktera je zabranjen
    [Fact]
    public void OnlyListedTransitions_AreAllowed()
    {
        var allowed = Allowed
            .Select(row => ((ReversalRequestStatus)row[0], (ReversalRequestStatus)row[1], (ReversalActor)row[2]))
            .ToHashSet();

        foreach (var from in Enum.GetValues<ReversalRequestStatus>())
        {
            foreach (var to in Enum.GetValues<ReversalRequestStatus>())
            {
                foreach (var actor in Enum.GetValues<ReversalActor>())
                {
                    Assert.Equal(allowed.Contains((from, to, actor)), ReversalRequestStateMachine.CanChange(from, to, actor));
                }
            }
        }
    }
}
