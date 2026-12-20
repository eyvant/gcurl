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

## Release

Releases are built with [eyvant/release-kit](https://github.com/eyvant/release-kit), at the
revision `release.toml` names, on Windows (the computer that holds the Android release key):

```bash
python tool/release.py tag       # tests on a checkout of HEAD, then the tag v<version> on GitHub
python tool/release.py build     # every platform of the tag into dist/v<version>/
python tool/release.py release   # publish them as the tag's GitHub Release
```

Set `version:` in `pubspec.yaml`, commit and push to `main` first. Each platform is checked out
from GitHub into a new place and built there: Windows (installer and portable zip) in a new
folder here, Android and Linux in a new container on `eyvant-test` (the tests before a tag
too). The APK is built with the debug key there and signed again here with the release key.
`release-notes.md` is the Release's text. A tag is never moved: after a fix, raise the version.
macOS, iOS and Web are not released: Apple platforms need a paid developer account to be
installable, and the web build is limited by the browser (see Develop above).

`tool/build.py` (Python 3.11+, no dependencies) is what each place runs; it builds from its
checkout with the tools on PATH, and works by hand too:

```bash
python tool/build.py           # here: on Windows the installer, the zip and the APK
python tool/build.py android   # or windows, linux, test
```

Files go to `dist/` (or `--out`), named `gcurl-<version>-<hash>-…`; the app's sidebar footer
shows the same commit (`-dirty` means the tree had uncommitted changes). The Windows
installer is built from `windows/installer.iss` with
[Inno Setup 6](https://jrsoftware.org/isinfo.php) (`winget install JRSoftware.InnoSetup`).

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
(gitignored, in the checkout `tool/release.py` runs from). It holds `storeFile`,
`storePassword`, `keyAlias` and `keyPassword`, or `storeFile` plus `propertiesFile=<path>` pointing at a file
outside the repo that holds the other three. Without it, `flutter build`
uses the debug key and `tool/build.py android` stops (`--debug-signed` to build anyway).

## CI

`.github/workflows/check.yml` runs `flutter analyze` and `flutter test` on pushes to `main` and
on pull requests. It builds no packages and publishes nothing.
