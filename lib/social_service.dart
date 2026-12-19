import 'package:cloud_functions/cloud_functions.dart';

class SocialService {
  SocialService() : _functions = FirebaseFunctions.instanceFor(region: 'asia-south1');
  final FirebaseFunctions _functions;

  Future<void> follow(String targetPublicId) async {
    await _functions.httpsCallable('followUser').call({'targetPublicId': targetPublicId.trim()});
  }

  Future<void> unfollow(String targetPublicId) async {
    await _functions.httpsCallable('unfollowUser').call({'targetPublicId': targetPublicId.trim()});
  }

  Future<void> recordVisit(String targetPublicId) async {
    await _functions.httpsCallable('recordProfileVisit').call({'targetPublicId': targetPublicId.trim()});
  }
}
