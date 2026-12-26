namespace Torvin.Model.Constants;

// Akcije u audit tragu
public static class AuditActions
{
    public const string CardBlocked = "CardBlocked";

    // Svaki prelaz statusa kartice osim blokiranja, koje ima svoju akciju
    public const string CardStatusChanged = "CardStatusChanged";

    // Korisnik je izabrao drugu primarnu karticu (na nju stiže novac): prethodna i nova
    public const string CardDefaultChanged = "CardDefaultChanged";

    // Knjižen prenos: stari i novi balans obje kartice
    public const string TransactionCompleted = "TransactionCompleted";

    // Admin je dodao novac na karticu: stari i novi balans, razlog u opisu
    public const string CardTopUp = "CardTopUp";

    // Svaki prelaz zahtjeva za novac (prihvaćen, odbijen uz razlog, otkazan, plaćen): stari i novi status
    public const string MoneyRequestStatusChanged = "MoneyRequestStatusChanged";

    // Zahtjev za poništenje: podnošenje i otkazivanje (korisnik), odobravanje i odbijanje uz razlog (admin)
    public const string ReversalRequested = "ReversalRequested";
    public const string ReversalCancelled = "ReversalCancelled";
    public const string ReversalApproved = "ReversalApproved";
    public const string ReversalRejected = "ReversalRejected";

    // Trajni nalog: prelaz statusa (pauza, nastavak, otkazivanje, pauza zbog kartice) i izmjena polja (stare i nove vrijednosti)
    public const string StandingOrderStatusChanged = "StandingOrderStatusChanged";
    public const string StandingOrderUpdated = "StandingOrderUpdated";

    // Uplata na cilj štednje i povlačenje s njega: stari i novi balans kartice i stanje cilja
    public const string SavingsDeposit = "SavingsDeposit";
    public const string SavingsWithdrawal = "SavingsWithdrawal";

    // Admin blokira i aktivira korisnika: stara i nova vrijednost IsActive, razlog blokade u opisu
    public const string UserDeactivated = "UserDeactivated";
    public const string UserActivated = "UserActivated";

    // Administrator sistema dodaje administratora i postavlja mu novu privremenu lozinku. Deaktivacija i aktivacija
    // administratora imaju iste akcije kao kod korisnika. Lozinke nema u zapisu
    public const string AdministratorCreated = "AdministratorCreated";
    public const string AdministratorPasswordReset = "AdministratorPasswordReset";

    // Admin je pregledao označenu transakciju: ishod i napomena
    public const string AnomalyReviewed = "AnomalyReviewed";
}
