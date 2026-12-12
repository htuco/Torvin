namespace Torvin.Model.Enums;

// Smjer iz pogleda prijavljenog korisnika: transakcija koju je poslao ili primio, ili zahtjev za novac koji je on
// poslao (Sent) ili koji je poslan njemu (Received)
public enum TransactionDirection
{
    Sent = 1,
    Received = 2,
}
