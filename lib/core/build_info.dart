import 'package:package_info_plus/package_info_plus.dart';

/// Git commit the app was built from, passed by CI as
/// `--dart-define=GIT_COMMIT=<sha>`. Empty when run without it. tool/build.py
/// appends `-dirty` when the working tree had uncommitted changes.
const gitCommit = String.fromEnvironment('GIT_COMMIT');

const _dirtySuffix = '-dirty';

/// App version and the commit it was built from.
class BuildInfo {
  const BuildInfo({required this.version, required this.buildNumber, required this.commit});

  final String version;
  final String buildNumber;
  final String commit;

  /// Seven-character hash, keeping any `-dirty` marker.
  String get shortCommit {
    final dirty = commit.endsWith(_dirtySuffix);
    final sha = dirty ? commit.substring(0, commit.length - _dirtySuffix.length) : commit;
    return (sha.length > 7 ? sha.substring(0, 7) : sha) + (dirty ? _dirtySuffix : '');
  }

  /// Compact form for the UI, e.g. `v0.1.2 · 0e9ece0` or `v0.1.2 · 0e9ece0-dirty`.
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
