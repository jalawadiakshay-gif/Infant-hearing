/// "Please update" prompt: the newest app build and the oldest build that may
/// still be used, set by the programme team on the admin dashboard and read
/// from Firestore `config/app`. Pure logic, so it can be tested.
library;

/// How strongly the installed build should be updated.
enum UpdateUrgency {
  /// Up to date (or nothing is known).
  none,

  /// A newer build exists: suggest it, the app keeps working.
  optional,

  /// This build is older than the oldest allowed one: the app stops until
  /// the new version is installed.
  required,
}

/// The `config/app` document.
class AppUpdateInfo {
  /// Build number (the `+N` of `version:` in pubspec.yaml) of the newest app.
  final int? latestBuild;

  /// Version name of the newest app, for display ("1.0.3").
  final String? latestVersion;

  /// Builds below this one must update.
  final int? minBuild;

  /// Where testers get the new version (an https link).
  final String? downloadUrl;

  /// Optional note from the programme team (shown as written).
  final String? message;

  const AppUpdateInfo({this.latestBuild, this.latestVersion, this.minBuild, this.downloadUrl, this.message});

  static const empty = AppUpdateInfo();

  /// Reads the stored document; anything malformed is ignored, so a typing
  /// mistake on the dashboard can never lock the app.
  factory AppUpdateInfo.fromMap(Map<String, dynamic>? data) {
    if (data == null) return empty;
    int? build(Object? v) => v is num && v.isFinite && v >= 1 && v == v.roundToDouble() ? v.toInt() : null;
    String? text(Object? v, int max) {
      if (v is! String) return null;
      final t = v.trim();
      return t.isEmpty ? null : (t.length > max ? t.substring(0, max) : t);
    }

    final url = text(data['downloadUrl'], 500);
    final uri = url == null ? null : Uri.tryParse(url);
    return AppUpdateInfo(
      latestBuild: build(data['latestBuild']),
      latestVersion: text(data['latestVersion'], 20),
      minBuild: build(data['minBuild']),
      downloadUrl: uri != null && uri.scheme == 'https' && uri.host.isNotEmpty ? url : null,
      message: text(data['message'], 300),
    );
  }

  /// What the installed [currentBuild] should do. An unknown build (null)
  /// never prompts.
  UpdateUrgency urgencyFor(int? currentBuild) {
    if (currentBuild == null) return UpdateUrgency.none;
    final min = minBuild;
    final latest = latestBuild;
    if (min != null && currentBuild < min) return UpdateUrgency.required;
    if (latest != null && currentBuild < latest) return UpdateUrgency.optional;
    return UpdateUrgency.none;
  }
}

/// The build number of the installed app ("3" → 3); null if unknown.
int? parseBuildNumber(String? raw) {
  final n = int.tryParse((raw ?? '').trim());
  return n != null && n >= 1 ? n : null;
}

/// How long "Later" hides the suggestion to update.
const updateSnooze = Duration(days: 3);

/// "Later" was tapped for this [latestBuild] less than [updateSnooze] ago.
/// A newer build than the one put off is suggested at once.
bool isUpdateSnoozed({
  required int? latestBuild,
  required int? snoozedBuild,
  required DateTime? snoozedUntil,
  required DateTime now,
}) {
  if (latestBuild == null || snoozedBuild == null || snoozedUntil == null) return false;
  return snoozedBuild >= latestBuild && now.isBefore(snoozedUntil);
}
