using Torvin.Model.Enums;
using Torvin.Model.Exceptions;

namespace Torvin.Services.StateMachines;

// Jedino mjesto koje odlučuje koji prelaz trajnog naloga je dozvoljen. Nalog mijenja vlasnik, admin ga može samo
// otkazati (uz razlog, istim prelazom kao vlasnik), a sistem ga pauzira
// kad kartica prestane biti aktivna i završava ga ili obara pri izvršenju (Worker). Pravila koja traže bazu (kartica,
// primalac, termini) provjerava servis poslije ove provjere
public static class StandingOrderStateMachine
{
    // Pravilo neuspjeha koje primjenjuje Worker: isti termin se pokušava najviše tri puta, sat jedan poslije drugog, a
    // poslije trećeg neuspjeha nalog prelazi u Failed
    public const int MaxAttemptsPerRun = 3;
    public static readonly TimeSpan RetryDelay = TimeSpan.FromHours(1);

    public const string SameStatus = "Nalog je već u tom statusu.";
    public const string CancelledIsFinal = "Otkazan nalog se ne može mijenjati.";
    public const string CompletedIsFinal = "Završen nalog se ne može mijenjati.";
    public const string FailedIsFinal = "Nalog koji nije uspio se ne može mijenjati. Napravite novi nalog.";
    public const string NotAllowed = "Ovaj prelaz naloga nije dozvoljen.";
    public const string EditNotAllowed = "Mijenjati se može samo aktivan ili pauziran nalog.";

    // Otkazan, završen i neuspio nalog nemaju izlaz, a historija pokušaja ostaje. Završava se i obara samo aktivan nalog,
    // jer se pauziran ne izvršava
    private static readonly HashSet<(StandingOrderStatus From, StandingOrderStatus To)> Transitions =
    [
        (StandingOrderStatus.Active, StandingOrderStatus.Paused),
        (StandingOrderStatus.Paused, StandingOrderStatus.Active),
        (StandingOrderStatus.Active, StandingOrderStatus.Cancelled),
        (StandingOrderStatus.Paused, StandingOrderStatus.Cancelled),
        (StandingOrderStatus.Active, StandingOrderStatus.Completed),
        (StandingOrderStatus.Active, StandingOrderStatus.Failed),
    ];

    public static bool CanChange(StandingOrderStatus from, StandingOrderStatus to) => Transitions.Contains((from, to));

    public static void EnsureCanChange(StandingOrderStatus from, StandingOrderStatus to)
    {
        if (!CanChange(from, to))
        {
            throw new BusinessException(Reason(from, to));
        }
    }

    // Iznos, kartica i termini se mijenjaju dok nalog još može biti izvršen
    public static bool CanEdit(StandingOrderStatus status) =>
        status is StandingOrderStatus.Active or StandingOrderStatus.Paused;

    public static void EnsureCanEdit(StandingOrderStatus status)
    {
        if (!CanEdit(status))
        {
            throw new BusinessException(EditNotAllowed);
        }
    }

    // Poruka kaže korisniku zašto prelaz nije moguć, a ne samo da nije
    private static string Reason(StandingOrderStatus from, StandingOrderStatus to) => from switch
    {
        _ when from == to => SameStatus,
        StandingOrderStatus.Cancelled => CancelledIsFinal,
        StandingOrderStatus.Completed => CompletedIsFinal,
        StandingOrderStatus.Failed => FailedIsFinal,
        _ => NotAllowed,
    };
}
