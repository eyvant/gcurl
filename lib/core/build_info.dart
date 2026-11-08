import 'package:package_info_plus/package_info_plus.dart';

/// Git commit the app was built from, passed by CI as
/// `--dart-define=GIT_COMMIT=<sha>`. Empty for local builds.
const gitCommit = String.fromEnvironment('GIT_COMMIT');

/// App version and the commit it was built from.
class BuildInfo {
  const BuildInfo({required this.version, required this.buildNumber, required this.commit});

  final String version;
  final String buildNumber;
  final String commit;

  String get shortCommit => commit.length > 7 ? commit.substring(0, 7) : commit;

  /// Compact form for the UI, e.g. `v0.1.2 · 0e9ece0`.
  String get label => 'v$version · ${commit.isEmpty ? 'local' : shortCommit}';

  /// Full form for copying, e.g. `gcurl 0.1.2+3 (0e9ece0…)`.
  String get full {
    final build = buildNumber.isEmpty ? '' : '+$buildNumber';
    return 'gcurl $version$build (${commit.isEmpty ? 'local build' : commit})';
  }

  static Future<BuildInfo>? _cached;

  static Future<BuildInfo> load() => _cached ??= _load();

  static Future<BuildInfo> _load() async {
    var version = '?';
    var buildNumber = '';
    try {
      final info = await PackageInfo.fromPlatform();
      version = info.version;
      buildNumber = info.buildNumber;
    } catch (_) {
      // Unsupported platform or plugin failure: still show the commit.
    }
    return BuildInfo(version: version, buildNumber: buildNumber, commit: gitCommit);
  }
}
