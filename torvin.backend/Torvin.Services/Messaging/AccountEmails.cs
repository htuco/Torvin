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

    private static EmailRequested Create(string email, string subject, string body) =>
        new(Guid.NewGuid(), email, subject, body);
}
