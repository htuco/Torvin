using Torvin.Model.Enums;
using Torvin.Model.Exceptions;
using Torvin.Services.StateMachines;

namespace Torvin.Tests;

public class MoneyRequestStateMachineTests
{
    public static TheoryData<MoneyRequestStatus, MoneyRequestStatus, MoneyRequestActor> Allowed => new()
    {
        { MoneyRequestStatus.Pending, MoneyRequestStatus.Accepted, MoneyRequestActor.Payer },
        { MoneyRequestStatus.Pending, MoneyRequestStatus.Rejected, MoneyRequestActor.Payer },
        { MoneyRequestStatus.Accepted, MoneyRequestStatus.Paid, MoneyRequestActor.Payer },
        { MoneyRequestStatus.Pending, MoneyRequestStatus.Cancelled, MoneyRequestActor.Requester },
        { MoneyRequestStatus.Accepted, MoneyRequestStatus.Cancelled, MoneyRequestActor.Requester },
        { MoneyRequestStatus.Pending, MoneyRequestStatus.Cancelled, MoneyRequestActor.Admin },
        { MoneyRequestStatus.Accepted, MoneyRequestStatus.Cancelled, MoneyRequestActor.Admin },
    };

    public static TheoryData<MoneyRequestStatus, MoneyRequestStatus, MoneyRequestActor, string> Forbidden => new()
    {
        { MoneyRequestStatus.Accepted, MoneyRequestStatus.Rejected, MoneyRequestActor.Payer, MoneyRequestStateMachine.AcceptedCannotBeRejected },
        { MoneyRequestStatus.Pending, MoneyRequestStatus.Paid, MoneyRequestActor.Payer, MoneyRequestStateMachine.AcceptBeforePaying },
        { MoneyRequestStatus.Rejected, MoneyRequestStatus.Paid, MoneyRequestActor.Payer, MoneyRequestStateMachine.RejectedIsFinal },
        { MoneyRequestStatus.Rejected, MoneyRequestStatus.Accepted, MoneyRequestActor.Payer, MoneyRequestStateMachine.RejectedIsFinal },
        { MoneyRequestStatus.Paid, MoneyRequestStatus.Cancelled, MoneyRequestActor.Requester, MoneyRequestStateMachine.PaidIsFinal },
        { MoneyRequestStatus.Paid, MoneyRequestStatus.Rejected, MoneyRequestActor.Payer, MoneyRequestStateMachine.PaidIsFinal },
        { MoneyRequestStatus.Cancelled, MoneyRequestStatus.Accepted, MoneyRequestActor.Payer, MoneyRequestStateMachine.CancelledIsFinal },
        { MoneyRequestStatus.Cancelled, MoneyRequestStatus.Paid, MoneyRequestActor.Payer, MoneyRequestStateMachine.CancelledIsFinal },
        { MoneyRequestStatus.Pending, MoneyRequestStatus.Cancelled, MoneyRequestActor.Payer, MoneyRequestStateMachine.OnlyRequesterCancels },
        { MoneyRequestStatus.Accepted, MoneyRequestStatus.Cancelled, MoneyRequestActor.Payer, MoneyRequestStateMachine.OnlyRequesterCancels },
        { MoneyRequestStatus.Pending, MoneyRequestStatus.Accepted, MoneyRequestActor.Requester, MoneyRequestStateMachine.OnlyPayerResponds },
        { MoneyRequestStatus.Pending, MoneyRequestStatus.Rejected, MoneyRequestActor.Requester, MoneyRequestStateMachine.OnlyPayerResponds },
        { MoneyRequestStatus.Accepted, MoneyRequestStatus.Paid, MoneyRequestActor.Requester, MoneyRequestStateMachine.OnlyPayerResponds },
        { MoneyRequestStatus.Accepted, MoneyRequestStatus.Accepted, MoneyRequestActor.Payer, MoneyRequestStateMachine.SameStatus },
        { MoneyRequestStatus.Cancelled, MoneyRequestStatus.Cancelled, MoneyRequestActor.Requester, MoneyRequestStateMachine.SameStatus },
        { MoneyRequestStatus.Accepted, MoneyRequestStatus.Pending, MoneyRequestActor.Payer, MoneyRequestStateMachine.NotAllowed },
        { MoneyRequestStatus.Accepted, MoneyRequestStatus.Pending, MoneyRequestActor.Requester, MoneyRequestStateMachine.NotAllowed },
        { MoneyRequestStatus.Paid, MoneyRequestStatus.Cancelled, MoneyRequestActor.Admin, MoneyRequestStateMachine.PaidIsFinal },
        { MoneyRequestStatus.Pending, MoneyRequestStatus.Accepted, MoneyRequestActor.Admin, MoneyRequestStateMachine.NotAllowed },
    };

    [Theory]
    [MemberData(nameof(Allowed))]
    public void AllowedTransition_Passes(MoneyRequestStatus from, MoneyRequestStatus to, MoneyRequestActor actor)
    {
        Assert.True(MoneyRequestStateMachine.CanChange(from, to, actor));
        MoneyRequestStateMachine.EnsureCanChange(from, to, actor);
    }

    [Theory]
    [MemberData(nameof(Forbidden))]
    public void ForbiddenTransition_ThrowsWithReason(MoneyRequestStatus from, MoneyRequestStatus to, MoneyRequestActor actor,
        string message)
    {
        var exception = Assert.Throws<BusinessException>(() => MoneyRequestStateMachine.EnsureCanChange(from, to, actor));

        Assert.False(MoneyRequestStateMachine.CanChange(from, to, actor));
        Assert.Equal(message, exception.Message);
    }

    // Tabela je tačno onih sedam prelaza: svaki drugi par statusa i aktera je zabranjen
    [Fact]
    public void OnlyListedTransitions_AreAllowed()
    {
        var allowed = Allowed.Select(row => ((MoneyRequestStatus)row[0], (MoneyRequestStatus)row[1], (MoneyRequestActor)row[2]))
            .ToHashSet();

        foreach (var from in Enum.GetValues<MoneyRequestStatus>())
        {
            foreach (var to in Enum.GetValues<MoneyRequestStatus>())
            {
                foreach (var actor in Enum.GetValues<MoneyRequestActor>())
                {
                    Assert.Equal(allowed.Contains((from, to, actor)), MoneyRequestStateMachine.CanChange(from, to, actor));
                }
            }
        }
    }

    // Plaćen, odbijen i otkazan zahtjev nemaju izlaz ni za jednu stranu ni za admina
    [Theory]
    [InlineData(MoneyRequestStatus.Paid)]
    [InlineData(MoneyRequestStatus.Rejected)]
    [InlineData(MoneyRequestStatus.Cancelled)]
    public void FinalStatus_HasNoWayOut(MoneyRequestStatus final)
    {
        foreach (var target in Enum.GetValues<MoneyRequestStatus>())
        {
            Assert.False(MoneyRequestStateMachine.CanChange(final, target, MoneyRequestActor.Payer));
            Assert.False(MoneyRequestStateMachine.CanChange(final, target, MoneyRequestActor.Requester));
            Assert.False(MoneyRequestStateMachine.CanChange(final, target, MoneyRequestActor.Admin));
        }
    }
}
