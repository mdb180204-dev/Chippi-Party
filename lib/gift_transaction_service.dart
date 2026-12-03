import 'wallet_service.dart';

class GiftTransactionService {
  static bool sendGift({
    required WalletService sender,
    required WalletService receiver,
    required int giftPrice,
  }) {
    if (giftPrice <= 0) {
      return false;
    }

    // প্রেরকের CC কমানো
    final success = sender.sendGift(giftPrice);

    if (!success) {
      return false;
    }

    // প্রাপকের Cashback ও Diamonds যোগ করা
    receiver.receiveGift(giftPrice);

    return true;
  }
}