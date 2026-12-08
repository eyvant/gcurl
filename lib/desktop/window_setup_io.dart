import 'dart:async';
import 'dart:io' show Platform, exit;
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

import 'window_chrome.dart';

const _kLeft = 'window.left';
const _kTop = 'window.top';
const _kWidth = 'window.width';
const _kHeight = 'window.height';
const _kMaximized = 'window.maximized';

/// Preferred first-launch size; shrunk to fit small screens.
const _defaultSize = Size(1360, 860);
const _minimumSize = Size(420, 560);

/// Share of the work area a first-launch window may take at most.
const _maxScreenShare = 0.88;

bool get _isDesktop => Platform.isWindows || Platform.isMacOS || Platform.isLinux;

Future<void> setupWindow() async {
  if (!_isDesktop) return;
  WidgetsFlutterBinding.ensureInitialized();
  await windowManager.ensureInitialized();
  await WindowChrome.init();

  // A hot restart keeps the native window: don't re-apply startup bounds.
  if (await windowManager.isVisible()) {
    _WindowMemory.instance.attach();
    return;
  }

  final prefs = await SharedPreferences.getInstance();
  final saved = _savedBounds(prefs);
  final maximized = prefs.getBool(_kMaximized) ?? false;
  final bounds = await _usable(saved) ? saved! : await _firstLaunchBounds();

  // gcurl draws the title bar (window_chrome.dart). The runners drop the caption on Windows
  // and the header bar on Linux; window_manager's styles would undo that, so only macOS takes
  // one (a transparent, full-size title bar keeping the traffic lights).
  final mac = WindowChrome.style == WindowChromeStyle.mac;
  await windowManager.waitUntilReadyToShow(
    WindowOptions(
      title: 'gcurl',
      minimumSize: _minimumSize,
      titleBarStyle: mac ? TitleBarStyle.hidden : null,
      windowButtonVisibility: mac ? true : null,
    ),
  );
  // Awaited here (not in the waitUntilReadyToShow callback, which nobody awaits) so the
  // window has its final size before runApp. On Windows the runner keeps it cloaked until
  // the first frame is drawn.
  await windowManager.setBounds(bounds);
  if (maximized) await windowManager.maximize();
  await windowManager.show();
  await windowManager.focus();
  _WindowMemory.instance.attach();
}

Rect? _savedBounds(SharedPreferences p) {
  final l = p.getDouble(_kLeft);
  final t = p.getDouble(_kTop);
  final w = p.getDouble(_kWidth);
  final h = p.getDouble(_kHeight);
  if (l == null || t == null || w == null || h == null) return null;
  return Rect.fromLTWH(l, t, w, h);
}

/// Saved bounds are only reused while a reasonable part of the window is
/// still on a connected display (monitors get unplugged or rearranged).
Future<bool> _usable(Rect? r) async {
  if (r == null || r.width < _minimumSize.width || r.height < _minimumSize.height) {
    return false;
  }
  try {
    final displays = await screenRetriever.getAllDisplays();
    for (final d in displays) {
      final area = _workArea(d);
      final overlap = area.intersect(r);
      // Title bar region must be reachable: at least 120×40 visible.
      if (overlap.width >= 120 && overlap.height >= 40 && r.top >= area.top - 8) {
        return true;
      }
    }
    return false;
  } catch (_) {
    return true; // Can't query displays: trust what we saved.
  }
}

Rect _workArea(Display d) {
  final pos = d.visiblePosition ?? Offset.zero;
  final size = d.visibleSize ?? d.size;
  return pos & size;
}

/// Centred on the primary display, at the preferred size or less.
Future<Rect> _firstLaunchBounds() async {
  try {
    final area = _workArea(await screenRetriever.getPrimaryDisplay());
    final w = math.min(_defaultSize.width, area.width * _maxScreenShare);
    final h = math.min(_defaultSize.height, area.height * _maxScreenShare);
    return Rect.fromCenter(
      center: area.center,
      width: math.max(w, _minimumSize.width),
      height: math.max(h, _minimumSize.height),
    );
  } catch (_) {
    return Offset(80, 60) & _defaultSize;
  }
}

/// Persists the window bounds as the user moves, resizes or maximizes it.
class _WindowMemory with WindowListener {
  _WindowMemory._();
  static final instance = _WindowMemory._();

  bool _attached = false;
  bool _closing = false;
  Timer? _debounce;

  void attach() {
    if (_attached) return;
    _attached = true;
    windowManager.addListener(this);
    // Intercept close so the final bounds are written before exit.
    windowManager.setPreventClose(true);
  }

  void _scheduleSave() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _save);
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final maximized = await windowManager.isMaximized();
      await prefs.setBool(_kMaximized, maximized);
      // Keep the restored (normal) bounds while maximized/minimized/fullscreen.
      if (maximized ||
          await windowManager.isMinimized() ||
          await windowManager.isFullScreen()) {
        return;
      }
      final b = await windowManager.getBounds();
      await prefs.setDouble(_kLeft, b.left);
      await prefs.setDouble(_kTop, b.top);
      await prefs.setDouble(_kWidth, b.width);
      await prefs.setDouble(_kHeight, b.height);
    } catch (_) {
      // Best effort only.
    }
  }

  @override
  void onWindowMoved() => _scheduleSave();

  @override
  void onWindowResized() => _scheduleSave();

  @override
  void onWindowMaximize() => _scheduleSave();

  @override
  void onWindowUnmaximize() => _scheduleSave();

  @override
  Future<void> onWindowClose() async {
    if (_closing) return;
    _closing = true;
    _debounce?.cancel();
    await _save();
    await windowManager.hide();
    // Exit from Dart only. windowManager.destroy() just posts WM_QUIT, which
    // leaves the window on screen while the engine tears down (seconds), and
    // racing that teardown with exit() can leave a windowless process that
    // keeps the executable locked.
    exit(0);
  }
}
