import 'package:package_info_plus/package_info_plus.dart';

/// The installed app's version (from the APK / app bundle, i.e. pubspec.yaml
/// `version:`), read once. Never hard-code the version in a screen.
class AppInfo {
  AppInfo._();

  static Future<String>? _label;

  /// "1.0.2 (3)" — version name and build number; '' if the platform does
  /// not report it (e.g. in widget tests).
  static Future<String> versionLabel() => _label ??= PackageInfo.fromPlatform()
      .then((p) => format(p.version, p.buildNumber))
      .catchError((Object _) => '');

  static String format(String version, String buildNumber) {
    if (version.isEmpty) return '';
    return buildNumber.isEmpty || buildNumber == '0' ? version : '$version ($buildNumber)';
  }
}
