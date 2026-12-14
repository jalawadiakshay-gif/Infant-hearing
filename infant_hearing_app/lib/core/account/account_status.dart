/// What the server says about the account saved on this phone.
///
/// Used to remove an account's data from the phone once the programme team
/// has deleted the account on the admin dashboard (at the person's request),
/// while keeping the data of an account that was only turned off.
enum ServerAccountState {
  /// The account exists and may be used.
  active,

  /// Deleted on the server: its records are gone there, and nothing saved on
  /// this phone can be uploaded any more.
  deleted,

  /// Turned off, or its password / PIN changed elsewhere: the session ends,
  /// but the phone keeps its records — they upload after the next sign-in.
  ended,

  /// No answer (offline, timeout, unknown error): ask again later.
  unknown,
}

/// The state behind a Firebase Auth error code from refreshing the session.
ServerAccountState serverAccountStateFor(String code) => switch (code) {
      'user-not-found' => ServerAccountState.deleted,
      'user-disabled' || 'user-token-expired' || 'invalid-user-token' => ServerAccountState.ended,
      _ => ServerAccountState.unknown,
    };

/// How often the account is checked while the app is used (at launch, after
/// signing in again on the phone, when the app comes back to the front and
/// when the internet returns — never more often than this, except at launch
/// and after signing in again).
const accountCheckInterval = Duration(minutes: 10);

/// Whether the account should be checked again now.
bool accountCheckDue({required DateTime? lastCheck, required DateTime now, Duration interval = accountCheckInterval}) {
  if (lastCheck == null || now.isBefore(lastCheck)) return true; // never, or the clock went back
  return now.difference(lastCheck) >= interval;
}

/// Saved settings (SharedPreferences keys) that belong to the account and are
/// removed with it. Settings of the phone itself — language, notification
/// choices, "update later" — stay. The saved sign-in and the upload queue
/// are removed by their own classes.
bool isAccountPref(String key) =>
    key.startsWith('questionnaire_') || // last questionnaire result (risk score)
    key == 'last_full_sync_at' || // ASHA "last synced"
    key == 'auth_token'; // left by older versions
