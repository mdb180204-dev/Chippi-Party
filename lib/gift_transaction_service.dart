import 'package:cloud_functions/cloud_functions.dart';

class GiftTransactionService {
  GiftTransactionService({FirebaseFunctions? functions})
      : _functions = functions ?? FirebaseFunctions.instanceFor(region: 'asia-south1');

  final FirebaseFunctions _functions;

  Future<Map<String, dynamic>> sendGift({
    required String receiverPublicId,
    required String giftName,
    required int price,
    required String requestId,
  }) async {
    final callable = _functions.httpsCallable('sendGift');
    final result = await callable.call({
      'receiverPublicId': receiverPublicId.trim(),
      'giftName': giftName,
      'price': price,
      'requestId': requestId,
    });
    return Map<String, dynamic>.from(result.data as Map);
  }
}
