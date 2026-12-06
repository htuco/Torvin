using Torvin.Model.Enums;
using Torvin.Model.Exceptions;

namespace Torvin.Services.StateMachines;

public enum ReversalActor
{
    Requester = 1,
    Admin = 2,
}

// Jedino mjesto koje odlučuje koji prelaz zahtjeva za poništenje je dozvoljen i kome. Pravila koja traže bazu (balans,
// zatvorena kartica) provjerava servis poslije ove provjere
public static class ReversalRequestStateMachine
{
    public const string SameStatus = "Zahtjev je već u tom statusu.";
    public const string ApprovedIsFinal = "Odobren zahtjev se ne može mijenjati.";
    public const string RejectedIsFinal = "Odbijen zahtjev se ne može mijenjati.";
    public const string CancelledIsFinal = "Otkazan zahtjev se ne može mijenjati.";
    public const string OnlyRequesterCancels = "Zahtjev može otkazati samo onaj ko ga je poslao.";
    public const string OnlyAdminDecides = "Zahtjev odobrava i odbija administrator.";
    public const string NotAllowed = "Ovaj prelaz zahtjeva nije dozvoljen.";

    // Admin odlučuje o zahtjevu koji čeka. Odobravanje knjiži korektivnu transakciju, pa je odluka konačna
    private static readonly HashSet<(ReversalRequestStatus From, ReversalRequestStatus To)> AdminTransitions =
    [
        (ReversalRequestStatus.Pending, ReversalRequestStatus.Approved),
        (ReversalRequestStatus.Pending, ReversalRequestStatus.Rejected),
    ];

    // Podnosilac može odustati samo dok admin nije odlučio
    private static readonly HashSet<(ReversalRequestStatus From, ReversalRequestStatus To)> RequesterTransitions =
    [
        (ReversalRequestStatus.Pending, ReversalRequestStatus.Cancelled),
    ];

    public static bool CanChange(ReversalRequestStatus from, ReversalRequestStatus to, ReversalActor actor) =>
        (actor == ReversalActor.Admin ? AdminTransitions : RequesterTransitions).Contains((from, to));

    public static void EnsureCanChange(ReversalRequestStatus from, ReversalRequestStatus to, ReversalActor actor)
    {
        if (!CanChange(from, to, actor))
        {
            throw new BusinessException(Reason(from, to, actor));
        }
    }

    // Poruka kaže zašto prelaz nije moguć, a ne samo da nije
    private static string Reason(ReversalRequestStatus from, ReversalRequestStatus to, ReversalActor actor) => (from, to) switch
    {
        _ when from == to => SameStatus,
        (ReversalRequestStatus.Approved, _) => ApprovedIsFinal,
        (ReversalRequestStatus.Rejected, _) => RejectedIsFinal,
        (ReversalRequestStatus.Cancelled, _) => CancelledIsFinal,
        (_, ReversalRequestStatus.Cancelled) when actor == ReversalActor.Admin => OnlyRequesterCancels,
        (_, ReversalRequestStatus.Approved or ReversalRequestStatus.Rejected) when actor == ReversalActor.Requester =>
            OnlyAdminDecides,
        _ => NotAllowed,
    };
}
