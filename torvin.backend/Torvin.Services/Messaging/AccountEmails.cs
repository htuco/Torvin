using Torvin.Model.Messages;

namespace Torvin.Services.Messaging;

// Mailovi o blokadi i aktivaciji računa. Blokiran korisnik ne može otvoriti aplikaciju, pa obavijest ide samo emailom
public static class AccountEmails
{
    public static EmailRequested Blocked(string firstName, string email, string reason) => Create(email,
        "Torvin: račun je blokiran",
        $"""
        Pozdrav {firstName},

        Administrator je blokirao vaš Torvin račun. Razlog: {reason}
        Kartice su blokirane, a trajni nalozi pauzirani. Za više informacija obratite se podršci.

        Torvin
        """);

    public static EmailRequested Activated(string firstName, string email) => Create(email,
        "Torvin: račun je ponovo aktivan",
        $"""
        Pozdrav {firstName},

        Administrator je ponovo aktivirao vaš Torvin račun i možete se prijaviti.
        Kartice blokirane uz račun ostaju blokirane dok ih administrator ne aktivira.

        Torvin
        """);

    public static EmailRequested AdministratorCreated(string firstName, string email, string username) => Create(email,
        "Torvin: otvoren je administratorski račun",
        $"""
        Pozdrav {firstName},

        Otvoren vam je administratorski račun za Torvin desktop aplikaciju. Korisničko ime: {username}
        Privremenu lozinku vam daje administrator sistema, a pri prvoj prijavi je morate promijeniti.

        Torvin
        """);

    public static EmailRequested AdministratorPasswordReset(string firstName, string email) => Create(email,
        "Torvin: postavljena je nova privremena lozinka",
        $"""
        Pozdrav {firstName},

        Administrator sistema je postavio novu privremenu lozinku za vaš račun. Stara lozinka više ne važi.
        Novu vam daje administrator sistema, a pri prijavi je morate promijeniti.

        Torvin
        """);

    public static EmailRequested AdministratorDeactivated(string firstName, string email, string reason) => Create(email,
        "Torvin: administratorski račun je deaktiviran",
        $"""
        Pozdrav {firstName},

        Administrator sistema je deaktivirao vaš administratorski račun. Razlog: {reason}

        Torvin
        """);

    public static EmailRequested AdministratorActivated(string firstName, string email) => Create(email,
        "Torvin: administratorski račun je ponovo aktivan",
        $"""
        Pozdrav {firstName},

        Administrator sistema je ponovo aktivirao vaš administratorski račun i možete se prijaviti.

        Torvin
        """);

    private static EmailRequested Create(string email, string subject, string body) =>
        new(Guid.NewGuid(), email, subject, body);
}
