using Torvin.Model.Constants;
using Torvin.Model.Exceptions;

namespace Torvin.Services.StateMachines;

public enum CardActor
{
    Owner = 1,
    Admin = 2,

    // Worker, kad kartici prođe datum isteka
    System = 3,
}

// Jedino mjesto koje odlučuje koji prelaz statusa kartice je dozvoljen i kome. Radi nad stalnim kodovima statusa,
// a pravila koja traže bazu (balans, ko je blokirao) provjerava servis poslije ove provjere
public static class CardStateMachine
{
    public const string SameStatus = "Kartica je već u tom statusu.";
    public const string StolenCannotBeActivated = "Kartica prijavljena kao ukradena ne može se ponovo aktivirati.";
    public const string LostCannotBeActivated = "Kartica prijavljena kao izgubljena ne može se ponovo aktivirati.";
    public const string ExpiredCannotBeUsed = "Istekla kartica ne može se ponovo koristiti.";
    public const string ClosedIsFinal = "Zatvorena kartica ne može promijeniti status.";
    public const string PendingNeedsCode = "Kartica još nije aktivirana kodom iz emaila.";
    public const string OnlyAdminCloses = "Karticu može zatvoriti samo administrator.";
    public const string NotAllowed = "Ovaj prelaz statusa kartice nije dozvoljen.";
    public const string BalanceMoveNotAllowed = "Novac se može prebaciti samo s aktivne, izgubljene, ukradene ili istekle kartice.";

    // Lost, Stolen, Expired i Closed nemaju izlaz: kartica se ne vraća u upotrebu, a historija ostaje. Karticu na čekanju
    // vlasnik može otkazati (zatvoriti), jer inače zauzima mjesto u granici otvorenih kartica
    private static readonly HashSet<(string From, string To)> OwnerTransitions =
    [
        (CardStatusCodes.Pending, CardStatusCodes.Active),
        (CardStatusCodes.Pending, CardStatusCodes.Closed),
        (CardStatusCodes.Active, CardStatusCodes.Blocked),
        (CardStatusCodes.Blocked, CardStatusCodes.Active),
        (CardStatusCodes.Active, CardStatusCodes.Lost),
        (CardStatusCodes.Active, CardStatusCodes.Stolen),
        (CardStatusCodes.Blocked, CardStatusCodes.Lost),
        (CardStatusCodes.Blocked, CardStatusCodes.Stolen),
    ];

    // Admin ne aktivira karticu na čekanju, jer to dokazuje samo vlasnik kodom iz svog emaila
    private static readonly HashSet<(string From, string To)> AdminTransitions =
    [
        (CardStatusCodes.Pending, CardStatusCodes.Closed),
        (CardStatusCodes.Active, CardStatusCodes.Blocked),
        (CardStatusCodes.Blocked, CardStatusCodes.Active),
        // Preuzima blokadu vlasnika, da je on više ne može sam ukloniti. Ko je već blokirao, provjerava servis
        (CardStatusCodes.Blocked, CardStatusCodes.Blocked),
        (CardStatusCodes.Active, CardStatusCodes.Lost),
        (CardStatusCodes.Active, CardStatusCodes.Stolen),
        (CardStatusCodes.Blocked, CardStatusCodes.Lost),
        (CardStatusCodes.Blocked, CardStatusCodes.Stolen),
        (CardStatusCodes.Active, CardStatusCodes.Closed),
        (CardStatusCodes.Blocked, CardStatusCodes.Closed),
        (CardStatusCodes.Lost, CardStatusCodes.Closed),
        (CardStatusCodes.Stolen, CardStatusCodes.Closed),
        (CardStatusCodes.Expired, CardStatusCodes.Closed),
    ];

    // Istek ne bira korisnik ni admin. Izgubljena i ukradena kartica već ne rade, pa njihov razlog ostaje
    private static readonly HashSet<(string From, string To)> SystemTransitions =
    [
        (CardStatusCodes.Pending, CardStatusCodes.Expired),
        (CardStatusCodes.Active, CardStatusCodes.Expired),
        (CardStatusCodes.Blocked, CardStatusCodes.Expired),
    ];

    public static bool CanChange(string fromCode, string toCode, CardActor actor) => (actor switch
    {
        CardActor.Admin => AdminTransitions,
        CardActor.System => SystemTransitions,
        _ => OwnerTransitions,
    }).Contains((fromCode, toCode));

    public static void EnsureCanChange(string fromCode, string toCode, CardActor actor)
    {
        if (!CanChange(fromCode, toCode, actor))
        {
            throw new BusinessException(Reason(fromCode, toCode, actor));
        }
    }

    // S aktivne kartice vlasnik prebacuje iznos po izboru. Izgubljena, ukradena i istekla nemaju izlaz, pa s njih ide
    // cijeli balans.
    // Blokiranu karticu vlasnik ili admin mogu deblokirati, pa novac na njoj nije zarobljen
    public static bool CanMoveBalance(string statusCode) =>
        statusCode == CardStatusCodes.Active || MovesWholeBalance(statusCode);

    public static bool MovesWholeBalance(string statusCode) =>
        statusCode is CardStatusCodes.Lost or CardStatusCodes.Stolen or CardStatusCodes.Expired;

    public static void EnsureCanMoveBalance(string statusCode)
    {
        if (!CanMoveBalance(statusCode))
        {
            throw new BusinessException(BalanceMoveNotAllowed);
        }
    }

    // Poruka kaže korisniku zašto prelaz nije moguć, a ne samo da nije
    private static string Reason(string fromCode, string toCode, CardActor actor) => (fromCode, toCode) switch
    {
        _ when fromCode == toCode => SameStatus,
        (CardStatusCodes.Stolen, CardStatusCodes.Active) => StolenCannotBeActivated,
        (CardStatusCodes.Lost, CardStatusCodes.Active) => LostCannotBeActivated,
        (CardStatusCodes.Closed, _) => ClosedIsFinal,
        (CardStatusCodes.Pending, _) => PendingNeedsCode,
        (_, CardStatusCodes.Closed) when actor == CardActor.Owner => OnlyAdminCloses,
        (CardStatusCodes.Expired, _) => ExpiredCannotBeUsed,
        _ => NotAllowed,
    };
}
