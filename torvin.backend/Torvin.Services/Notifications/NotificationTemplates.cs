using System.Globalization;
using Torvin.Model.Constants;
using Torvin.Model.Enums;

namespace Torvin.Services.Notifications;

// Svi naslovi i tekstovi notifikacija na jednom mjestu. Imena se ne mijenjaju po padežima (to se ne može izvesti iz
// imena), pa druga strana ide na kraj teksta: "Pošiljalac: Emir Kovačević."
public static class NotificationTemplates
{
    // Format iznosa ne zavisi od kulture sistema, pa je isti u Dockeru i u testovima: 1.245,00 BAM
    internal static readonly NumberFormatInfo AmountFormat = new()
    {
        NumberDecimalSeparator = ",",
        NumberGroupSeparator = ".",
        NumberDecimalDigits = 2,
    };

    public static string Amount(decimal amount, string currencyCode) =>
        $"{amount.ToString("N2", AmountFormat)} {currencyCode}";

    public static NotificationDraft TransactionReceived(int receiverUserId, int transactionId, string amount,
        string receiverCardLast4, string senderName) =>
        new(receiverUserId, NotificationType.TransactionReceived, "Primljena uplata",
            $"Primili ste {amount} na karticu •••• {receiverCardLast4}. Pošiljalac: {senderName}.", transactionId);

    public static NotificationDraft TransactionSent(int senderUserId, int transactionId, string amount,
        string senderCardLast4, string receiverName) =>
        new(senderUserId, NotificationType.TransactionSent, "Uplata poslana",
            $"Poslali ste {amount} s kartice •••• {senderCardLast4}. Primalac: {receiverName}.", transactionId);

    // Admin je dodao novac na karticu. Razlog je obavezan, pa ga vlasnik vidi u samoj notifikaciji
    public static NotificationDraft CardToppedUp(int ownerUserId, int transactionId, string amount, string cardLast4,
        string? reason) =>
        new(ownerUserId, NotificationType.TransactionReceived, "Dopuna kartice",
            $"Administrator je dodao {amount} na karticu •••• {cardLast4}. Razlog: {reason?.Trim()}", transactionId);

    // Prenos između mojih kartica: jedna poruka vlasniku umjesto "Primili ste" i "Poslali ste" istoj osobi
    public static NotificationDraft BalanceMoved(int ownerUserId, int transactionId, string amount, string fromCardLast4,
        string toCardLast4) =>
        new(ownerUserId, NotificationType.TransactionSent, "Novac prebačen",
            $"Prebačeno {amount} s kartice •••• {fromCardLast4} na karticu •••• {toCardLast4}.", transactionId);

    // Zahtjev za novac: nov ide platiocu, prihvatanje i odbijanje podnosiocu, otkazivanje platiocu. Druga strana je na kraju
    public static NotificationDraft MoneyRequestReceived(int payerUserId, int moneyRequestId, string amount, string? note,
        string requesterName) =>
        new(payerUserId, NotificationType.MoneyRequest, "Novi zahtjev za novac",
            string.IsNullOrWhiteSpace(note)
                ? $"Traži se {amount}. Podnosilac: {requesterName}."
                : $"Traži se {amount}: {note.Trim()}. Podnosilac: {requesterName}.",
            moneyRequestId);

    public static NotificationDraft MoneyRequestAccepted(int requesterUserId, int moneyRequestId, string amount,
        string payerName) =>
        new(requesterUserId, NotificationType.MoneyRequest, "Zahtjev prihvaćen",
            $"Vaš zahtjev za {amount} je prihvaćen. Platilac: {payerName}.", moneyRequestId);

    // Odbijanje uvijek ima razlog (upute), pa ga podnosilac vidi u samoj notifikaciji
    public static NotificationDraft MoneyRequestRejected(int requesterUserId, int moneyRequestId, string amount,
        string payerName, string reason) =>
        new(requesterUserId, NotificationType.MoneyRequest, "Zahtjev odbijen",
            $"Vaš zahtjev za {amount} je odbijen. Platilac: {payerName}. Razlog: {reason.Trim()}", moneyRequestId);

    public static NotificationDraft MoneyRequestCancelled(int payerUserId, int moneyRequestId, string amount,
        string requesterName) =>
        new(payerUserId, NotificationType.MoneyRequest, "Zahtjev otkazan",
            $"Zahtjev za {amount} je otkazan. Podnosilac: {requesterName}.", moneyRequestId);

    // Admin je otkazao zahtjev: javlja se objema stranama, svakoj s drugom stranom u tekstu. Razlog je obavezan
    public static NotificationDraft MoneyRequestCancelledByAdmin(int userId, int moneyRequestId, string amount,
        string counterparty, string reason) =>
        new(userId, NotificationType.MoneyRequest, "Zahtjev otkazan",
            $"Administrator je otkazao zahtjev za {amount}. {counterparty}. Razlog: {reason.Trim()}", moneyRequestId);

    // Odluka o zahtjevu za poništenje. Sve tri pokazuju na zahtjev (RelatedEntityId). Odobren ide podnosiocu, a primalac
    // originala saznaje da mu je iznos skinut; odbijen ide samo podnosiocu, uvijek s obrazloženjem (upute)
    public static NotificationDraft ReversalApproved(int requesterUserId, int reversalRequestId, string referenceNumber,
        string amount) =>
        new(requesterUserId, NotificationType.TransactionReversed, "Poništenje odobreno",
            $"Transakcija {referenceNumber} je poništena i {amount} je vraćeno na vašu karticu.", reversalRequestId);

    public static NotificationDraft ReversalDebited(int receiverUserId, int reversalRequestId, string referenceNumber,
        string amount, string cardLast4) =>
        new(receiverUserId, NotificationType.TransactionReversed, "Transakcija poništena",
            $"Administrator je poništio transakciju {referenceNumber}. Sa kartice •••• {cardLast4} skinuto je {amount}.",
            reversalRequestId);

    public static NotificationDraft ReversalRejected(int requesterUserId, int reversalRequestId, string referenceNumber,
        string reason) =>
        new(requesterUserId, NotificationType.TransactionReversed, "Poništenje odbijeno",
            $"Zahtjev za poništenje transakcije {referenceNumber} je odbijen. Razlog: {reason.Trim()}", reversalRequestId);

    // Ishod trajnog naloga ide vlasniku i pokazuje na nalog. Primalac uspješnog plaćanja dobija "Primljena uplata" iz
    // TransactionCompleted. Razlog neuspjeha je poruka servisa, ista kao kod ručnog prenosa
    public static NotificationDraft StandingOrderExecuted(int ownerUserId, int standingOrderId, string amount,
        string cardLast4, string recipientName, bool lastTerm) =>
        new(ownerUserId, NotificationType.StandingOrderExecuted, "Trajni nalog izvršen",
            $"Plaćeno {amount} s kartice •••• {cardLast4}.{(lastTerm ? " Ovo je bio zadnji termin naloga." : "")} Primalac: {recipientName}.",
            standingOrderId);

    public static NotificationDraft StandingOrderFailed(int ownerUserId, int standingOrderId, string amount,
        string reason, string recipientName, bool stopped) =>
        new(ownerUserId, NotificationType.StandingOrderExecuted,
            stopped ? "Trajni nalog zaustavljen" : "Trajni nalog nije izvršen",
            $"Plaćanje {amount} nije izvršeno. {reason} " +
            (stopped ? "Nalog je zaustavljen poslije tri neuspjela pokušaja." : "Novi pokušaj je za sat.") +
            $" Primalac: {recipientName}.",
            standingOrderId);

    public static NotificationDraft StandingOrderCancelledByAdmin(int ownerUserId, int standingOrderId, string amount,
        string recipientName, string reason) =>
        new(ownerUserId, NotificationType.StandingOrderExecuted, "Trajni nalog otkazan",
            $"Administrator je otkazao trajni nalog za {amount}. Primalac: {recipientName}. Razlog: {reason.Trim()}",
            standingOrderId);

    public static NotificationDraft SavingsGoalReached(int ownerUserId, int savingsGoalId, string goalName,
        string targetAmount) =>
        new(ownerUserId, NotificationType.SavingsGoalReached, "Cilj štednje dostignut",
            $"Cilj \"{goalName}\" je dostignut: {targetAmount}.", savingsGoalId);

    // Budžet: prvo upozorenje kad potrošnja dođe do praga, drugo kad pređe limit. Pokazuje na budžet. Mjesec je u tekstu,
    // jer kategorija dodijeljena staroj transakciji upozorava za njen mjesec
    public static NotificationDraft BudgetNear(int ownerUserId, int budgetId, string categoryName, int year, int month,
        int percent, string spent, string limit) =>
        new(ownerUserId, NotificationType.BudgetWarning, "Budžet skoro potrošen",
            $"Potrošili ste {percent} % budžeta za kategoriju {categoryName} ({month:00}/{year}): {spent} od {limit}.",
            budgetId);

    public static NotificationDraft BudgetOver(int ownerUserId, int budgetId, string categoryName, int year, int month,
        string spent, string limit) =>
        new(ownerUserId, NotificationType.BudgetWarning, "Budžet prekoračen",
            $"Prešli ste mjesečni budžet za kategoriju {categoryName} ({month:00}/{year}): {spent} od {limit}.", budgetId);

    // Anomalija: šta je neuobičajeno (iznos, nov primalac, lokalno vrijeme) i šta korisnik da uradi. Pokazuje na transakciju
    public static NotificationDraft AnomalyDetected(int senderUserId, int transactionId, string amount,
        string? newRecipientName, string localTime) =>
        new(senderUserId, NotificationType.Anomaly, "Neuobičajena transakcija",
            $"Neuobičajena transakcija: {amount} " +
            (newRecipientName is null ? "" : $"novom primaocu ({newRecipientName}) ") +
            $"u {localTime}. Ako niste vi, blokirajte karticu.", transactionId);

    public static NotificationDraft NewsPublished(int userId, int newsId, string newsTitle) =>
        new(userId, NotificationType.System, "Nova obavijest", newsTitle, newsId);

    // Nalozi staju zajedno s karticom, a ne nastavljaju se sami
    private const string OrdersPaused = " Trajni nalozi s ove kartice su pauzirani.";

    // Istek javlja sistem. Balans nije izgubljen, pa poruka kaže i šta se s njim može
    public static NotificationDraft CardExpired(int ownerUserId, int cardId, string last4, string? balance, bool hasPausedOrders) =>
        new(ownerUserId, NotificationType.CardStatusChanged, "Kartica je istekla",
            $"Kartica •••• {last4} je istekla i više se ne može koristiti." +
            (hasPausedOrders ? OrdersPaused : "") +
            (balance is null ? "" : $" Balans od {balance} možete prebaciti na svoju drugu aktivnu karticu."), cardId);

    // Razlog se dodaje samo kad je status mijenjao administrator, jer vlasnik zna zašto je sam mijenjao
    public static NotificationDraft CardStatusChanged(int ownerUserId, int cardId, string last4, string newStatusCode,
        string newStatusName, bool changedByAdmin, string? reason, bool hasPausedOrders)
    {
        var (type, title, message) = newStatusCode switch
        {
            CardStatusCodes.Blocked => (NotificationType.CardBlocked, "Kartica blokirana",
                $"Kartica •••• {last4} je blokirana."),
            CardStatusCodes.Lost => (NotificationType.CardStatusChanged, "Kartica prijavljena kao izgubljena",
                $"Kartica •••• {last4} je prijavljena kao izgubljena i više se ne može koristiti."),
            CardStatusCodes.Stolen => (NotificationType.CardStatusChanged, "Kartica prijavljena kao ukradena",
                $"Kartica •••• {last4} je prijavljena kao ukradena i više se ne može koristiti."),
            _ => (NotificationType.CardStatusChanged, "Status kartice promijenjen",
                $"Administrator je promijenio status kartice •••• {last4} u \"{newStatusName}\"."),
        };

        // Prije razloga, koji može biti dug, da se u listi vidi i kad je poruka skraćena
        if (hasPausedOrders)
        {
            message += OrdersPaused;
        }

        if (changedByAdmin && !string.IsNullOrWhiteSpace(reason))
        {
            message += $" Razlog: {reason.Trim()}";
        }

        return new NotificationDraft(ownerUserId, type, title, message, cardId);
    }
}
