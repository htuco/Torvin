/// Stalni kodovi tipa transakcije koje aplikacija razlikuje, isti kao `TransactionTypeCodes` na backendu. Naziv za
/// prikaz stiže s API-ja.
abstract final class TransactionTypeCodes {
  /// Prebacivanje balansa izgubljene ili ukradene kartice na moju aktivnu karticu. Pošiljalac i primalac sam ja.
  static const String ownCardTransfer = 'OwnCardTransfer';
}
