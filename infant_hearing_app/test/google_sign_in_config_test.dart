import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:infant_hearing_app/features/auth/providers/auth_provider.dart';

/// Google sign-in on Android needs the project's web client ID in the code
/// (the app does not use the google-services Gradle plugin). When
/// google-services.json is downloaded again, the two must still match.
void main() {
  final config = jsonDecode(File('android/app/google-services.json').readAsStringSync()) as Map<String, dynamic>;
  final oauthClients = [
    for (final client in config['client'] as List)
      for (final o in (client['oauth_client'] as List? ?? const [])) o as Map<String, dynamic>,
  ];

  test('the Google web client ID is the one in google-services.json', () {
    final webClients = {for (final o in oauthClients) if (o['client_type'] == 3) o['client_id']};
    expect(webClients, contains(AuthProvider.googleWebClientId));
  });

  test('google-services.json has an Android sign-in client for the app package', () {
    final android = oauthClients.where((o) => o['client_type'] == 1).toList();
    expect(android, isNotEmpty, reason: 'add the signing key SHA-1 in Firebase and download the file again');
    for (final o in android) {
      expect((o['android_info'] as Map)['package_name'], 'com.example.infant_hearing_app');
    }
  });
}
