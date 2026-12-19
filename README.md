# gcurl

A cross-platform graphical curl, built with Flutter (Windows, macOS, Linux,
Android, iOS and Web).

- Compose requests: method, URL, query params, headers, body (JSON / text /
  XML / form), Basic or Bearer auth, redirects, TLS verification, timeout.
- Paste a `curl` command into the URL bar to import it; copy any request back
  out as curl for Bash, CMD or PowerShell.
- Response body (pretty JSON, images), headers, and a `curl -v` style log.
- Local request history; the desktop window remembers its size and position.

## Develop

```bash
flutter pub get
flutter run -d windows   # or macos, linux, chrome, an emulator…
flutter test
```

The web build still compiles, but it is of little use for a curl tool: the
browser only lets a request through when the server allows cross-origin
access (CORS), forbids headers such as `Cookie`, `Host` and `User-Agent`, and
controls redirects and TLS checks itself.

## Local release build

`tool/build.py` (Python 3.9+, no dependencies) builds the Android APK (arm64-v8a only) and a Windows
zip into `dist/`, named `gcurl-<version>-<hash>-…`. The version comes from
`pubspec.yaml`, and the app's sidebar footer shows the same commit (`-dirty` in
a file name means the tree had uncommitted changes). Windows also gets a
`…-windows-x64-setup.exe` installer, built from `windows/installer.iss` with
[Inno Setup 6](https://jrsoftware.org/isinfo.php); the script installs that
with winget when it is missing, and builds only the zip if that fails.

```bash
python tool/build.py           # both platforms
python tool/build.py android   # or windows
```

## App icon

The icon is drawn in code (`IconVariant.flat` in `tool/icon/icon_painter.dart`).
Regenerate all platform icons after changing it:

```bash
flutter test tool/icon/render_icon_test.dart
dart run flutter_launcher_icons
```

## Android signing

Official APKs are signed with the gcurl release key. Verify a download with
`apksigner verify --print-certs gcurl-*.apk`; the certificate SHA-256 must be

```
3ec591f7f3183eb69c3bc7bfc775e197b16ce128ca37266774b8cd343a3b23e6
```

Release builds are signed with the key named in `android/key.properties`
(gitignored). It holds `storeFile`, `storePassword`, `keyAlias` and
`keyPassword`, or `storeFile` plus `propertiesFile=<path>` pointing at a file
outside the repo that holds the other three. Without it, release builds use
the debug key.

In CI the same values come from repository secrets — `ANDROID_KEYSTORE_BASE64`
(the `.jks`, base64-encoded), `ANDROID_STORE_PASSWORD`, `ANDROID_KEY_ALIAS`,
`ANDROID_KEY_PASSWORD` — and the optional repository variable
`ANDROID_CERT_SHA256` (lowercase hex, no colons) makes the build fail if the
APKs end up signed with any other certificate. Tag builds fail outright when
the secrets are missing, so a Release never ships debug-signed APKs.

## CI

`.github/workflows/build.yml` runs only when a version tag is pushed (or by
hand from the Actions tab). To release, set `version:` in `pubspec.yaml`,
commit, then tag that version:

```bash
git tag v1.0.0
git push origin v1.0.0
```

The tag must match the pubspec version or the run fails. It analyzes and
tests, then builds Android (signed
arm64-v8a APK + AAB), Windows (x64 zip and installer, VC++ runtime bundled) and Linux (x64) and uploads
them as workflow artifacts. When all three succeed, a GitHub Release named
after the tag is published with versioned files (`gcurl-<version>-…`),
`SHA256SUMS` and install notes. macOS, iOS and Web are not built in CI: Apple
platforms need a paid developer account to be installable, and the web build
is limited by the browser (see Develop above).
