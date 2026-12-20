/// Local wallet math helper for previews only.
/// Actual balance changes must always go through trusted Cloud Functions.
class WalletService {
  int coinBalance;
  int diamondBalance;
  int crystalBalance;

  WalletService({
    this.coinBalance = 0,
    this.diamondBalance = 0,
    this.crystalBalance = 0,
  });

  /// Gift sending preview. Server-side sendGift is authoritative.
  bool sendGift(int giftPrice) {
    if (giftPrice <= 0 || coinBalance < giftPrice) return false;
    coinBalance -= giftPrice;
    return true;
  }

  /// Recipient gets Diamonds 1:1 with the gift face value.
  int calculateDiamonds(int giftPrice) =>
      giftPrice > 0 ? giftPrice : 0;

  /// Company-funded gift bonus is separate Crystals (20%).
  int calculateCrystals(int giftPrice) =>
      giftPrice > 0 ? (giftPrice * 20) ~/ 100 : 0;

  /// Preview only: credit Diamonds and Crystals separately.
  /// Crystals are NOT added to CC automatically.
  void receiveGift(int giftPrice) {
    if (giftPrice <= 0) return;
    diamondBalance += calculateDiamonds(giftPrice);
    crystalBalance += calculateCrystals(giftPrice);
  }

  /// Confirmed conversion: 1 Crystal = 1 CC.
  bool redeemCrystals(int amount) {
    if (amount <= 0 || crystalBalance < amount) return false;
    crystalBalance -= amount;
    coinBalance += amount;
    return true;
  }
}
