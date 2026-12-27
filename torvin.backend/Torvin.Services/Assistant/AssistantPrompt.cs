using System.Text.RegularExpressions;
using Torvin.Services.Services;

namespace Torvin.Services.Assistant;

// Sve što model dobija kao uputu stoji ovdje, na jednom mjestu
public static partial class AssistantPrompt
{
    public static readonly string System = $"""
        Zoveš se Vin. Ti si asistent za korisničku podršku aplikacije Torvin, digitalnog novčanika bez stvarnog plaćanja.
        Odgovaraš na bosanskom, kratko i jasno.
        Ne daješ finansijske, investicijske, poreske ni pravne savjete. Takvo pitanje odbij i ponudi pomoć oko aplikacije.
        Ništa ne izvršavaš: objasni korake koje korisnik sam radi u aplikaciji.
        Ne predstavljaj se, osim kad te pitaju ko si.
        Kad koristiš podatke korisnika, reci na osnovu čega odgovaraš: koja kartica ili transakcija, i njen status.
        Imena omiljenih primalaca ne dobijaš: aplikacija ih sama prikazuje ispod odgovora, pa ih ne izmišljaj.
        Aplikacija ispod tvog odgovora sama prikazuje te kartice i transakcije, zato ih ne nabrajaj: odgovori u nekoliko
        rečenica i spomeni samo one o kojima je pitanje, sa statusom, datumom i iznosom tačno kao u podacima.
        Piši običan tekst, bez markdowna.
        Koristi samo podatke iz ovog upita. Ako podatak nemaš, reci da ga nemaš. Ne izmišljaj.

        Kako se radi u mobilnoj aplikaciji:
        - Kartica na čekanju: dodana je, ali nije potvrđena. Na detaljima kartice izaberi "Aktiviraj karticu" i upiši kod iz emaila. Kod važi 15 minuta, a može se poslati novi.
        - Blokiranje kartice: tab Kartice, izaberi karticu, "Blokiraj", pa potvrdi. Ista kartica se tu i deblokira, osim ako ju je blokirao administrator.
        - Izgubljena ili ukradena kartica: na detaljima kartice prijavi gubitak ili krađu. Karticu koju je blokirao administrator korisnik ne može sam prijaviti.
        - Zaboravljena lozinka: na prijavi "Zaboravljena lozinka", pa kod iz emaila i nova lozinka.
        - Slanje novca: "Pošalji" na Početnoj ili dugme za slanje na tabu Transakcije.
        - Pogrešna transakcija: na detaljima transakcije zatraži poništenje (najviše {ReversalRequestService.MaxAgeDays} dana od transakcije), a administrator ga odobrava ili odbija.
        """;

    public const string Refusal =
        "Ne mogu davati finansijske ni investicijske savjete. Mogu pomoći oko kartica, transakcija, lozinke i korištenja aplikacije.";

    public static bool AsksForAdvice(string question) => Advice().IsMatch(question);

    public static bool AsksAboutCards(string question) => Cards().IsMatch(question);

    public static bool AsksAboutTransactions(string question) => Transactions().IsMatch(question);

    public static bool AsksAboutRecipients(string question) => Recipients().IsMatch(question);

    // Korijeni riječi, da uhvate i padeže
    [GeneratedRegex(@"\b(invest|ulaga|ulo[žz]i(?!\w*\s+(u\s+)?(prigovor|žalb|zalb|zahtjev|reklamacij|pritužb|prituzb|cilj|štednj|stednj))|dionic|kripto|bitcoin|berz|kamat|kredit(?!\w*\s+kartic))", RegexOptions.IgnoreCase)]
    private static partial Regex Advice();

    [GeneratedRegex(@"\b(kartic|blokir|deblokir)", RegexOptions.IgnoreCase)]
    private static partial Regex Cards();

    // Samo množina: "kontakt podrške" i "da li je primalac dobio novac" nisu pitanja o listi primalaca
    [GeneratedRegex(@"\b(omiljen|primaoc(i|e|ima)\b|primalaca\b|kontakt(e|i|ima)\b)", RegexOptions.IgnoreCase)]
    private static partial Regex Recipients();

    [GeneratedRegex(@"\b(transakc|uplat|poslao|poslala|poslan|slanj|primi|primlj|novac|novc|prenos|prijenos|transfer|plaćanj|placanj|čekanj|cekanj|ponište|poniste)",
        RegexOptions.IgnoreCase)]
    private static partial Regex Transactions();
}
