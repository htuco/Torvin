namespace Torvin.Model.Enums;

// Izveden iz računa, bez posebne kolone: blokiran je račun koji je admin blokirao, a neverifikovan onaj bez potvrđenog
// emaila. Blokada ima prednost, jer blokiran korisnik ne može ništa bez obzira na email
public enum UserStatus
{
    Active = 1,
    Blocked = 2,
    Unverified = 3,
}
