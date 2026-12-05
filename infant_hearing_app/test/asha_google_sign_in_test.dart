import 'package:flutter_test/flutter_test.dart';
import 'package:infant_hearing_app/data/models/v2/app_user.dart';
import 'package:infant_hearing_app/features/asha/providers/asha_provider.dart';

/// Google sign-in on the ASHA screen must only ever open an ASHA account that
/// the worker linked in Profile — never make someone an ASHA worker.
void main() {
  AppUser user(String role) => AppUser(uid: 'u1', name: 'X', phone: '9000000000', role: role);

  test('a Google account linked to an ASHA profile may continue', () {
    expect(AshaProvider.checkGoogleProfile(user('asha')), AshaGoogleCheck.asha);
  });

  test('a Google account with no profile was never linked → refused', () {
    expect(AshaProvider.checkGoogleProfile(null), AshaGoogleCheck.notLinked);
  });

  test('a parent (or any other role) using Google on the ASHA screen → refused', () {
    for (final role in ['parent', 'clinician', 'admin']) {
      expect(AshaProvider.checkGoogleProfile(user(role)), AshaGoogleCheck.notAsha, reason: role);
    }
  });
}
