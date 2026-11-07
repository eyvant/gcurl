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

On the web, requests go through the browser, so CORS applies and redirects /
TLS checks are browser-controlled.

## App icon

The icon artwork is `assets/brand/source/gcurl_icon.webp`. Regenerate all
platform icons after changing it:

```bash
flutter test tool/icon/render_icon_test.dart
dart run flutter_launcher_icons
```

## CI

`.github/workflows/build.yml` analyzes and tests, then builds every platform
and uploads the results as workflow artifacts. iOS is built unsigned.
