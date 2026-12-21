
import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';

class AgoraTokenService {
  static const String serverUrl =
      'https://chippi-party-token-server.onrender.com/rtc-token';

  static Future<Map<String, dynamic>> getToken({
    required String channelName,
    required String roomId,
    required int uid,
  }) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('Please login first');
    }

    final idToken = await user.getIdToken();

    if (idToken == null) {
      throw Exception('Firebase login token not found');
    }

    final client = HttpClient();

    try {
      final request = await client.postUrl(Uri.parse(serverUrl));

      request.headers.set(
        HttpHeaders.authorizationHeader,
        'Bearer $idToken',
      );
      request.headers.contentType = ContentType.json;

      request.write(jsonEncode({
        'channelName': channelName,
        'roomId': roomId,
        'uid': uid,
      }));

      final response = await request.close();
      final responseBody = await response.transform(utf8.decoder).join();

      final data = jsonDecode(responseBody) as Map<String, dynamic>;

      if (response.statusCode != 200) {
        throw Exception(data['error'] ?? 'Token request failed');
      }

      return data;
    } finally {
      client.close();
    }
  }
}
