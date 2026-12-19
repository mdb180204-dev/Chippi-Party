import 'package:cloud_functions/cloud_functions.dart';

class ReferralService {
  ReferralService() : _functions = FirebaseFunctions.instanceFor(region: 'asia-south1');
  final FirebaseFunctions _functions;
  Future<String> register(String referrerPublicId) async {
    final result = await _functions.httpsCallable('registerReferral').call({
      'referrerPublicId': referrerPublicId.trim(),
    });
    return (result.data as Map)['status'].toString();
  }
}
