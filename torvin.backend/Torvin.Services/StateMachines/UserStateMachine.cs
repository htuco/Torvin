using Torvin.Model.Enums;
using Torvin.Model.Exceptions;

namespace Torvin.Services.StateMachines;

// Jedino mjesto koje odlučuje da li se korisnik može blokirati ili aktivirati. Status je izveden (IsActive i potvrda
// emaila, u UserService), pa aktivacija vraća račun u Active ili Unverified, zavisno od emaila. Istovremene promjene
// hvata uslovni upis u servisu
public static class UserStateMachine
{
    public const string AlreadyBlocked = "Korisnik je već blokiran.";
    public const string NotBlocked = "Korisnik nije blokiran.";

    public static void EnsureCanBlock(UserStatus status)
    {
        if (status == UserStatus.Blocked)
        {
            throw new BusinessException(AlreadyBlocked);
        }
    }

    public static void EnsureCanActivate(UserStatus status)
    {
        if (status != UserStatus.Blocked)
        {
            throw new BusinessException(NotBlocked);
        }
    }
}
