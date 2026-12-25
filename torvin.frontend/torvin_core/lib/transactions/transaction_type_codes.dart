/// Stalni kodovi tipa transakcije koje aplikacija razlikuje, isti kao `TransactionTypeCodes` na backendu. Naziv za
/// prikaz stiže s API-ja.
abstract final class TransactionTypeCodes {
  /// Prenos drugom korisniku.
  static const String transfer = 'Transfer';

  /// Plaćanje zahtjeva za novac.
  static const String moneyRequest = 'MoneyRequest';

  /// Prebacivanje balansa izgubljene ili ukradene kartice na moju aktivnu karticu. Pošiljalac i primalac sam ja.
  static const String ownCardTransfer = 'OwnCardTransfer';

  /// Izvršenje trajnog naloga (Worker), prenos drugom korisniku.
  static const String standingOrder = 'StandingOrder';

  /// Povrat novca po odobrenom poništenju.
  static const String correction = 'Correction';

  /// Administrator je dodao novac na karticu. Pošiljalac i primalac sam ja, a kartice pošiljaoca nema.
  static const String topUp = 'TopUp';
}
