import 'package:cloud_functions/cloud_functions.dart';

class DiamondExchangeService {
  DiamondExchangeService() : _functions = FirebaseFunctions.instanceFor(region: 'asia-south1');
  final FirebaseFunctions _functions;
  Future<Map<String, dynamic>> request() async {
    final result = await _functions.httpsCallable('requestDiamondExchange').call();
    return Map<String, dynamic>.from(result.data as Map);
  }
}
