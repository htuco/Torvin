using Torvin.Model.Constants;
using Torvin.Model.Exceptions;

namespace Torvin.Services.StateMachines;

// Jedino mjesto koje odlučuje koji prelaz transakcije je dozvoljen. Knjižena transakcija se ne mijenja, osim što je
// odobreno poništenje prevede u Poništena. Neuspješna i poništena su konačne
public static class TransactionStateMachine
{
    public const string NotReversible = "Poništiti se može samo uspješan prenos ili plaćen zahtjev za novac.";
    public const string NotAllowed = "Ovaj prelaz transakcije nije dozvoljen.";

    private static readonly HashSet<(string From, string To)> Transitions =
    [
        (TransactionStatusCodes.Completed, TransactionStatusCodes.Reversed),
    ];

    public static void EnsureCanChange(string fromCode, string toCode)
    {
        if (!Transitions.Contains((fromCode, toCode)))
        {
            throw new BusinessException(toCode == TransactionStatusCodes.Reversed ? NotReversible : NotAllowed);
        }
    }
}
