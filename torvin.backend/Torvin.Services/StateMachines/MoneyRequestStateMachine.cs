using Torvin.Model.Enums;
using Torvin.Model.Exceptions;

namespace Torvin.Services.StateMachines;

public enum MoneyRequestActor
{
    Requester = 1,
    Payer = 2,
    Admin = 3,
}

// Jedino mjesto koje odlučuje koji prelaz zahtjeva za novac je dozvoljen i kome. Pravila koja traže bazu (balans,
// kartica, valuta) provjerava servis poslije ove provjere
public static class MoneyRequestStateMachine
{
    public const string SameStatus = "Zahtjev je već u tom statusu.";
    public const string PaidIsFinal = "Plaćen zahtjev se ne može mijenjati. Povrat ide kroz zahtjev za poništenje transakcije.";
    public const string RejectedIsFinal = "Odbijen zahtjev se ne može mijenjati.";
    public const string CancelledIsFinal = "Otkazan zahtjev se ne može mijenjati.";
    public const string AcceptedCannotBeRejected = "Prihvaćen zahtjev se više ne može odbiti.";
    public const string AcceptBeforePaying = "Zahtjev se prvo mora prihvatiti.";
    public const string OnlyRequesterCancels = "Zahtjev može otkazati samo onaj ko ga je poslao.";
    public const string OnlyPayerResponds = "Zahtjev prihvata, odbija i plaća onaj od koga se traži.";
    public const string NotAllowed = "Ovaj prelaz zahtjeva nije dozvoljen.";

    // Platilac odgovara na zahtjev i plaća prihvaćen. Plaćanje je poseban korak, pa prihvaćen zahtjev znači "platit ću"
    private static readonly HashSet<(MoneyRequestStatus From, MoneyRequestStatus To)> PayerTransitions =
    [
        (MoneyRequestStatus.Pending, MoneyRequestStatus.Accepted),
        (MoneyRequestStatus.Pending, MoneyRequestStatus.Rejected),
        (MoneyRequestStatus.Accepted, MoneyRequestStatus.Paid),
    ];

    // Podnosilac otkazuje dok zahtjev nije plaćen ni odbijen. Zahtjev nema rok, pa bez otkazivanja prihvaćen a neplaćen
    // zahtjev ne bi imao izlaz
    private static readonly HashSet<(MoneyRequestStatus From, MoneyRequestStatus To)> RequesterTransitions =
    [
        (MoneyRequestStatus.Pending, MoneyRequestStatus.Cancelled),
        (MoneyRequestStatus.Accepted, MoneyRequestStatus.Cancelled),
    ];

    // Admin samo zaustavlja otvoren zahtjev, uz razlog. Ne prihvata ga, ne odbija i ne plaća umjesto korisnika
    private static readonly HashSet<(MoneyRequestStatus From, MoneyRequestStatus To)> AdminTransitions =
    [
        (MoneyRequestStatus.Pending, MoneyRequestStatus.Cancelled),
        (MoneyRequestStatus.Accepted, MoneyRequestStatus.Cancelled),
    ];

    public static bool CanChange(MoneyRequestStatus from, MoneyRequestStatus to, MoneyRequestActor actor) => (actor switch
    {
        MoneyRequestActor.Payer => PayerTransitions,
        MoneyRequestActor.Admin => AdminTransitions,
        _ => RequesterTransitions,
    }).Contains((from, to));

    public static void EnsureCanChange(MoneyRequestStatus from, MoneyRequestStatus to, MoneyRequestActor actor)
    {
        if (!CanChange(from, to, actor))
        {
            throw new BusinessException(Reason(from, to, actor));
        }
    }

    // Poruka kaže korisniku zašto prelaz nije moguć, a ne samo da nije
    private static string Reason(MoneyRequestStatus from, MoneyRequestStatus to, MoneyRequestActor actor) => (from, to) switch
    {
        _ when from == to => SameStatus,
        (MoneyRequestStatus.Paid, _) => PaidIsFinal,
        (MoneyRequestStatus.Rejected, _) => RejectedIsFinal,
        (MoneyRequestStatus.Cancelled, _) => CancelledIsFinal,
        (_, MoneyRequestStatus.Cancelled) when actor == MoneyRequestActor.Payer => OnlyRequesterCancels,
        (_, MoneyRequestStatus.Accepted or MoneyRequestStatus.Rejected or MoneyRequestStatus.Paid)
            when actor == MoneyRequestActor.Requester => OnlyPayerResponds,
        (MoneyRequestStatus.Accepted, MoneyRequestStatus.Rejected) => AcceptedCannotBeRejected,
        (MoneyRequestStatus.Pending, MoneyRequestStatus.Paid) => AcceptBeforePaying,
        _ => NotAllowed,
    };
}
