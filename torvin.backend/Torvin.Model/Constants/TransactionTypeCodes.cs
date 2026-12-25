namespace Torvin.Model.Constants;

public static class TransactionTypeCodes
{
    public const string Transfer = "Transfer";
    public const string Correction = "Correction";
    public const string StandingOrder = "StandingOrder";
    public const string MoneyRequest = "MoneyRequest";

    // Vlasnik prebaci iznos na svoju drugu karticu, a s izgubljene ili ukradene cijeli balans (pošiljalac je i primalac)
    public const string OwnCardTransfer = "OwnCardTransfer";

    // Admin dodaje novac na karticu. Vlasnik je i pošiljalac i primalac, a kartice pošiljaoca nema
    public const string TopUp = "TopUp";

    // Sistemski kodovi: ne brišu se, jer se na njih veže logika
    public static readonly IReadOnlyList<string> All = [Transfer, Correction, StandingOrder, MoneyRequest, OwnCardTransfer, TopUp];
}
