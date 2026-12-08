// The title bar gcurl draws itself on desktops, in place of the system's: a row of its own
// buttons (home_page.dart). The system still moves, snaps and resizes the window; gcurl says
// where.
//
// Windows: the runner keeps the frame on three sides and drops the caption (win32_window.cpp).
// The top edge resizes from inside the window, the minimize, maximize and close buttons are
// drawn here, and on Windows 11 the maximize button is the system's to hit-test so hovering it
// offers Snap layouts. Windows 10 keeps its 1 px top edge, drawn by DWM.
// Linux: on GNOME and Wayland the window has client-side decorations without the header bar
// (my_application.cc); the buttons follow the desktop's layout (gtk-decoration-layout) and
// clicks on an empty title bar its settings. Other X11 window managers (tiling ones) keep
// their own title bar, and nothing here shows.
// macOS: the traffic lights stay, moved onto that row (MainFlutterWindow.swift).

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';

import '../ui/design.dart';
import 'double_click.dart';

enum WindowChromeStyle {
  /// The system's title bar (mobile, web, X11 window managers other than GNOME Shell).
  none,
  windows,

  /// GNOME and other client-side decorated GTK windows.
  gtk,
  mac,
}

/// A caption button.
enum _Button { minimize, maximize, close }

/// What a click on an empty title bar does (GTK and macOS settings).
enum _Action { toggleMaximize, minimize, menu, none }

abstract final class WindowChrome {
  static const _channel = MethodChannel('gcurl/window');

  /// The title bar's height: the row above the URL field.
  static const double height = 40;

  static WindowChromeStyle style = WindowChromeStyle.none;

  /// gcurl draws the title bar (and places the caption buttons) on this desktop.
  static bool get active => style != WindowChromeStyle.none;

  /// Windows 11: the system hit-tests the maximize button (Snap layouts) and reports its
  /// hover and press in [_maximizeState].
  static bool _snapLayouts = false;

  static List<_Button> _left = const [];
  static List<_Button> _right = const [];
  static _Action _doubleClick = _Action.toggleMaximize;
  static _Action _middleClick = _Action.none;
  static _Action _rightClick = _Action.menu;

  static final maximized = ValueNotifier(false);
  static final focused = ValueNotifier(true);
  static final fullScreen = ValueNotifier(false);

  /// 0 normal, 1 hovered, 2 pressed: the system's tracking of the maximize button.
  static final _maximizeState = ValueNotifier(0);

  /// Anything the insets and buttons depend on.
  static final Listenable changes = Listenable.merge([
    maximized,
    focused,
    fullScreen,
  ]);

  static const double _windowsButtonWidth = 46;
  static const double _gtkSlot = 32;
  static const double _gtkEdge = 6;

  /// Room the title bar keeps clear at its start: the traffic lights (macOS) or the buttons
  /// a GTK layout puts on the left.
  static double get leading => switch (style) {
    WindowChromeStyle.mac => fullScreen.value ? 0 : 78,
    WindowChromeStyle.gtk => _gtkWidth(_left),
    _ => 0,
  };

  /// Buttons sit in the window's top left corner (the traffic lights, a GTK layout with
  /// buttons on the left): a sidebar there starts below a [WindowTitleBar].
  static bool get startsWithButtons =>
      style == WindowChromeStyle.mac ||
      (style == WindowChromeStyle.gtk && _left.isNotEmpty);

  /// Room for the caption buttons at the title bar's end.
  static double get trailing => switch (style) {
    WindowChromeStyle.windows => fullScreen.value ? 0 : _windowsButtonWidth * 3,
    WindowChromeStyle.gtk => _gtkWidth(_right),
    _ => 0,
  };

  static double _gtkWidth(List<_Button> buttons) =>
      buttons.isEmpty || fullScreen.value
      ? 0
      : buttons.length * _gtkSlot + _gtkEdge;

  static bool _initialized = false;

  /// After windowManager.ensureInitialized, before runApp.
  static Future<void> init() async {
    if (_initialized || kIsWeb) return;
    _initialized = true;
    final platform = defaultTargetPlatform;
    if (platform != TargetPlatform.windows &&
        platform != TargetPlatform.linux &&
        platform != TargetPlatform.macOS) {
      return;
    }
    Map<String, Object?>? info;
    try {
      info = await _channel.invokeMapMethod<String, Object?>('info');
    } catch (_) {
      // An older runner: the system's title bar.
    }
    if (info == null) return;
    switch (platform) {
      case TargetPlatform.windows:
        style = WindowChromeStyle.windows;
        _snapLayouts = info['snapLayouts'] == true;
        _right = const [_Button.minimize, _Button.maximize, _Button.close];
      case TargetPlatform.linux:
        if (info['customFrame'] != true) return;
        style = WindowChromeStyle.gtk;
        _parseLayout(info['layout'] as String? ?? 'appmenu:close');
        _doubleClick = _gtkAction(
          info['doubleClick'] as String?,
          _Action.toggleMaximize,
        );
        _middleClick = _gtkAction(info['middleClick'] as String?, _Action.none);
        _rightClick = _gtkAction(info['rightClick'] as String?, _Action.menu);
      case TargetPlatform.macOS:
        style = WindowChromeStyle.mac;
        _doubleClick = switch (info['doubleClick']) {
          'Minimize' => _Action.minimize,
          'None' => _Action.none,
          _ => _Action.toggleMaximize,
        };
        _rightClick = _Action.none;
      default:
        return;
    }
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'maximizeButton' && call.arguments is int) {
        _maximizeState.value = call.arguments as int;
      } else if (call.method == 'fullScreen' && call.arguments is bool) {
        fullScreen.value = call.arguments as bool;
      }
      return null;
    });
    windowManager.addListener(_Listener());
    try {
      maximized.value = await windowManager.isMaximized();
      fullScreen.value = await windowManager.isFullScreen();
      focused.value = await windowManager.isFocused();
    } catch (_) {
      // Best effort: the listener corrects them.
    }
  }

  /// gtk-decoration-layout, e.g. "appmenu:minimize,maximize,close" or "close:": the buttons
  /// before the colon go left, the others right; items gcurl has no button for are skipped.
  static void _parseLayout(String layout) {
    List<_Button> side(String s) => [
      for (final name in s.split(',')) ?_Button.values.asNameMap()[name.trim()],
    ];
    final parts = layout.split(':');
    _left = side(parts.first);
    _right = parts.length > 1 ? side(parts[1]) : const [];
  }

  static _Action _gtkAction(String? name, _Action fallback) => switch (name) {
    'toggle-maximize' ||
    'toggle-maximize-horizontally' ||
    'toggle-maximize-vertically' => _Action.toggleMaximize,
    'minimize' => _Action.minimize,
    'menu' => _Action.menu,
    'none' || 'lower' || 'toggle-shade' => _Action.none,
    _ => fallback,
  };

  static Future<void> toggleMaximize() async {
    // Windows: the runner, as its maximize button does. window_manager reads the window's
    // placement without initializing it there, so its maximize may do nothing.
    if (style == WindowChromeStyle.windows) {
      await _channel.invokeMethod('toggleMaximize');
      return;
    }
    if (await windowManager.isMaximized()) {
      await windowManager.unmaximize();
    } else {
      await windowManager.maximize();
    }
  }

  static Future<void> _run(_Action action, Offset global, double ratio) async {
    switch (action) {
      case _Action.toggleMaximize:
        await toggleMaximize();
      case _Action.minimize:
        await windowManager.minimize();
      case _Action.menu when style == WindowChromeStyle.gtk:
        await windowManager.popUpWindowMenu();
      case _Action.menu:
        await _channel.invokeMethod('systemMenu', {
          'x': (global.dx * ratio).round(),
          'y': (global.dy * ratio).round(),
        });
      case _Action.none:
        break;
    }
  }

  /// The DWM frame (Windows 11 border, shadow) follows gcurl's appearance.
  static void _darkFrame(bool dark) {
    if (style != WindowChromeStyle.windows) return;
    unawaited(
      _channel.invokeMethod('darkFrame', {'dark': dark}).catchError((_) {}),
    );
  }

  static Rect? _sentMaximize;

  /// Where the maximize button is, in the view's physical pixels (Windows 11).
  static void _reportMaximize(Rect? physical) {
    if (!_snapLayouts || physical == _sentMaximize) return;
    _sentMaximize = physical;
    final r = physical ?? Rect.zero;
    unawaited(
      _channel
          .invokeMethod('maximizeButton', {
            'left': r.left.round(),
            'top': r.top.round(),
            'right': r.right.round(),
            'bottom': r.bottom.round(),
          })
          .catchError((_) {}),
    );
  }
}

class _Listener with WindowListener {
  Future<void> _sync() async {
    // Windows: the maximize and unmaximize events (from WM_SIZE) are right, isMaximized may
    // not be (see WindowChrome.toggleMaximize).
    if (WindowChrome.style == WindowChromeStyle.windows) return;
    try {
      WindowChrome.maximized.value = await windowManager.isMaximized();
    } catch (_) {}
  }

  @override
  void onWindowMaximize() => WindowChrome.maximized.value = true;

  @override
  void onWindowUnmaximize() => WindowChrome.maximized.value = false;

  // Snapping, Win+Up and the like maximize without every platform saying so.
  @override
  void onWindowResized() => _sync();

  @override
  void onWindowResize() => _sync();

  @override
  void onWindowRestore() => _sync();

  @override
  void onWindowFocus() => WindowChrome.focused.value = true;

  @override
  void onWindowBlur() => WindowChrome.focused.value = false;

  @override
  void onWindowEnterFullScreen() => WindowChrome.fullScreen.value = true;

  @override
  void onWindowLeaveFullScreen() => WindowChrome.fullScreen.value = false;
}

/// Around the app (MaterialApp.builder): the caption buttons over every page, dialogs
/// included, in the title bar's corner; the frame's appearance on Windows.
class WindowFrame extends StatefulWidget {
  const WindowFrame({super.key, required this.child});
  final Widget child;

  @override
  State<WindowFrame> createState() => _WindowFrameState();
}

class _WindowFrameState extends State<WindowFrame> {
  Brightness? _brightness;

  // An overlay of its own around the app's navigator, for the buttons' tooltips.
  late final OverlayEntry _entry = OverlayEntry(builder: _content);

  @override
  void didUpdateWidget(WindowFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    _entry.markNeedsBuild();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final b = Theme.of(context).brightness;
    if (b != _brightness) {
      _brightness = b;
      WindowChrome._darkFrame(b == Brightness.dark);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!WindowChrome.active || WindowChrome.style == WindowChromeStyle.mac) {
      return widget.child;
    }
    return Overlay(initialEntries: [_entry]);
  }

  // Outside the navigator: no Material above to give text its style.
  Widget _buttons(List<_Button> buttons, {required bool start}) => Material(
    type: MaterialType.transparency,
    child: _CaptionButtons(buttons, start: start),
  );

  Widget _content(BuildContext context) {
    return Stack(
      textDirection: TextDirection.ltr,
      children: [
        widget.child,
        ListenableBuilder(
          listenable: WindowChrome.fullScreen,
          builder: (context, _) {
            if (WindowChrome.fullScreen.value) return const SizedBox.shrink();
            return Stack(
              textDirection: TextDirection.ltr,
              children: [
                if (WindowChrome._left.isNotEmpty)
                  Positioned(
                    top: 0,
                    left: 0,
                    child: _buttons(WindowChrome._left, start: true),
                  ),
                if (WindowChrome._right.isNotEmpty)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: _buttons(WindowChrome._right, start: false),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Moves the window when dragged (snapping as the system's title bar does); a double click,
/// middle click or right click does what the desktop says (maximize, the window menu...). Put
/// it behind a title bar's content, where nothing else takes the pointer.
class WindowDragArea extends StatefulWidget {
  const WindowDragArea({super.key, this.child});
  final Widget? child;

  @override
  State<WindowDragArea> createState() => _WindowDragAreaState();
}

class _WindowDragAreaState extends State<WindowDragArea> {
  // Timed by a clock of its own: the events' time stamps can't be relied on for this on every
  // platform.
  final _clock = Stopwatch()..start();
  Duration? _lastDown;
  Offset? _lastAt;

  /// A double click's second press is down: its release acts, and it moves nothing.
  Offset? _doubleAt;

  void _down(PointerDownEvent e) {
    final ratio = MediaQuery.devicePixelRatioOf(context);
    if (e.kind != PointerDeviceKind.mouse) {
      if (e.buttons != kPrimaryButton) return;
    }
    if (e.buttons == kMiddleMouseButton) {
      unawaited(
        WindowChrome._run(WindowChrome._middleClick, e.position, ratio),
      );
      return;
    }
    if (e.buttons != kPrimaryButton) return;
    final last = _lastDown, at = _lastAt;
    if (last != null &&
        at != null &&
        _clock.elapsed - last <= doubleClickTime() &&
        (e.position - at).distance <= kDoubleTapSlop) {
      _lastDown = null;
      _doubleAt = e.position;
      return;
    }
    _doubleAt = null;
    _lastDown = _clock.elapsed;
    _lastAt = e.position;
  }

  void _up(PointerUpEvent e) {
    final at = _doubleAt;
    _doubleAt = null;
    if (at == null) return;
    unawaited(
      WindowChrome._run(
        WindowChrome._doubleClick,
        at,
        MediaQuery.devicePixelRatioOf(context),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child ?? const SizedBox.expand();
    if (!WindowChrome.active) return child;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _down,
      onPointerUp: _up,
      onPointerCancel: (_) => _doubleAt = null,
      // The move starts once the mouse has moved: alone in the arena, a pan recognizer would
      // otherwise win, and start the system's move, on every press, and a double click never
      // got through.
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: {
          PanGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<PanGestureRecognizer>(
                () => PanGestureRecognizer(debugOwner: this),
                (r) => r
                  ..onlyAcceptDragOnThreshold = true
                  ..onStart = (_) {
                    if (_doubleAt != null) return;
                    _lastDown = null;
                    unawaited(windowManager.startDragging());
                  },
              ),
          TapGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                () => TapGestureRecognizer(debugOwner: this),
                (r) => r
                  ..onSecondaryTapUp = (d) => unawaited(
                    WindowChrome._run(
                      WindowChrome._rightClick,
                      d.globalPosition,
                      MediaQuery.devicePixelRatioOf(context),
                    ),
                  ),
              ),
        },
        child: child,
      ),
    );
  }
}

/// A title bar where nothing else is one (above the sidebar on macOS): empty room to move the window by,
/// clear of the caption buttons. Nothing where the system draws the title bar.
class WindowTitleBar extends StatelessWidget {
  const WindowTitleBar({super.key});

  @override
  Widget build(BuildContext context) {
    if (!WindowChrome.active) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: WindowChrome.fullScreen,
      builder: (context, _) => SizedBox(
        height: WindowChrome.fullScreen.value ? 0 : WindowChrome.height,
        child: const WindowDragArea(),
      ),
    );
  }
}

/// Keeps the caption buttons' corner (and the traffic lights') clear in a bar laid out by
/// hand: [leading] at its start, [trailing] at its end.
class WindowInset extends StatelessWidget {
  const WindowInset.leading({super.key}) : _leading = true;
  const WindowInset.trailing({super.key}) : _leading = false;
  final bool _leading;

  @override
  Widget build(BuildContext context) {
    if (!WindowChrome.active) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: WindowChrome.fullScreen,
      builder: (context, _) => SizedBox(
        width: _leading ? WindowChrome.leading : WindowChrome.trailing,
      ),
    );
  }
}

class _CaptionButtons extends StatelessWidget {
  const _CaptionButtons(this.buttons, {required this.start});
  final List<_Button> buttons;
  final bool start;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: WindowChrome.changes,
    builder: (context, _) {
      final gtk = WindowChrome.style == WindowChromeStyle.gtk;
      return SizedBox(
        height: WindowChrome.height,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (gtk && start) const SizedBox(width: WindowChrome._gtkEdge),
            for (final b in buttons) gtk ? _GtkButton(b) : _WindowsButton(b),
            if (gtk && !start) const SizedBox(width: WindowChrome._gtkEdge),
          ],
        ),
      );
    },
  );
}

String _tooltip(_Button b) => switch (b) {
  _Button.minimize => 'Minimize',
  _Button.maximize => WindowChrome.maximized.value ? 'Restore Down' : 'Maximize',
  _Button.close => 'Close',
};

Future<void> _press(_Button b) async {
  switch (b) {
    case _Button.minimize:
      await windowManager.minimize();
    case _Button.maximize:
      await WindowChrome.toggleMaximize();
    case _Button.close:
      // Through window_setup, which saves the bounds, as the system's button was.
      await windowManager.close();
  }
}

/// Windows 11's caption buttons (Windows 10 has the same glyphs in Segoe MDL2 Assets): 46 px
/// wide, the title bar's height, a gray wash on hover and red for close.
class _WindowsButton extends StatefulWidget {
  const _WindowsButton(this.button);
  final _Button button;

  @override
  State<_WindowsButton> createState() => _WindowsButtonState();
}

class _WindowsButtonState extends State<_WindowsButton> {
  bool _hover = false;
  bool _down = false;

  /// The system tracks this one (Windows 11, Snap layouts): its state comes from the runner.
  bool get _native =>
      widget.button == _Button.maximize && WindowChrome._snapLayouts;

  @override
  Widget build(BuildContext context) {
    if (_native) {
      return _MaximizeReporter(
        child: ValueListenableBuilder<int>(
          valueListenable: WindowChrome._maximizeState,
          builder: (context, state, _) => _face(context, state),
        ),
      );
    }
    final state = _down ? 2 : (_hover ? 1 : 0);
    return Tooltip(
      message: _tooltip(widget.button),
      waitDuration: const Duration(milliseconds: 600),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() {
          _hover = false;
          _down = false;
        }),
        child: Listener(
          onPointerDown: (e) {
            if (e.buttons == kPrimaryButton) setState(() => _down = true);
          },
          onPointerCancel: (_) => setState(() => _down = false),
          onPointerUp: (_) {
            if (!_down) return;
            setState(() => _down = false);
            unawaited(_press(widget.button));
          },
          child: _face(context, state),
        ),
      ),
    );
  }

  Widget _face(BuildContext context, int state) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final close = widget.button == _Button.close;
    final ink = dark ? Colors.white : Colors.black;
    final Color fill;
    if (state == 0) {
      fill = Colors.transparent;
    } else if (close) {
      fill = state == 1 ? const Color(0xFFC42B1C) : const Color(0xFFC83C30);
    } else {
      fill = ink.withValues(
        alpha: dark
            ? (state == 1 ? 0.0605 : 0.0419)
            : (state == 1 ? 0.0373 : 0.0241),
      );
    }
    // Windows 11's caption colors: TextFillColorPrimary, disabled when the window is inactive.
    final Color glyph;
    if (close && state > 0) {
      glyph = state == 1 ? Colors.white : Colors.white.withValues(alpha: 0.7);
    } else if (!WindowChrome.focused.value) {
      glyph = ink.withValues(alpha: dark ? 0.3628 : 0.3614);
    } else {
      glyph = ink.withValues(alpha: dark ? 1 : 0.8956);
    }
    final kind = switch (widget.button) {
      _Button.maximize when WindowChrome.maximized.value => _Glyph.restore,
      _Button.maximize => _Glyph.maximize,
      _Button.minimize => _Glyph.minimize,
      _Button.close => _Glyph.close,
    };
    return Semantics(
      button: true,
      label: _tooltip(widget.button),
      // As the system's: the hover fades in briefly, a press shows at once.
      child: TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: fill),
        duration: state == 1
            ? const Duration(milliseconds: 100)
            : Duration.zero,
        builder: (context, color, child) =>
            ColoredBox(color: color ?? fill, child: child),
        child: SizedBox(
          width: WindowChrome._windowsButtonWidth,
          height: WindowChrome.height,
          child: _GlyphBox(kind, glyph, rounded: WindowChrome._snapLayouts),
        ),
      ),
    );
  }
}

enum _Glyph { minimize, maximize, restore, close }

/// A caption glyph drawn as Windows draws its own: 10 px, strokes one device pixel wide
/// (rounded to whole pixels when scaled), on the pixel grid so they stay sharp at any scale
/// and wherever the button lands. Windows 11 rounds the squares' corners.
class _GlyphBox extends LeafRenderObjectWidget {
  const _GlyphBox(this.glyph, this.color, {required this.rounded});
  final _Glyph glyph;
  final Color color;
  final bool rounded;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderGlyph(
    glyph,
    color,
    rounded,
    MediaQuery.devicePixelRatioOf(context),
  );

  @override
  void updateRenderObject(BuildContext context, _RenderGlyph r) => r
    ..glyph = glyph
    ..color = color
    ..rounded = rounded
    ..ratio = MediaQuery.devicePixelRatioOf(context);
}

class _RenderGlyph extends RenderBox {
  _RenderGlyph(this._glyph, this._color, this._rounded, this._ratio);

  _Glyph _glyph;
  set glyph(_Glyph v) {
    if (v == _glyph) return;
    _glyph = v;
    markNeedsPaint();
  }

  Color _color;
  set color(Color v) {
    if (v == _color) return;
    _color = v;
    markNeedsPaint();
  }

  bool _rounded;
  set rounded(bool v) {
    if (v == _rounded) return;
    _rounded = v;
    markNeedsPaint();
  }

  double _ratio;
  set ratio(double v) {
    if (v == _ratio) return;
    _ratio = v;
    markNeedsPaint();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void paint(PaintingContext context, Offset offset) {
    final r = _ratio;
    // Everything in device pixels from here, the canvas scaled back to logical ones.
    final global = localToGlobal(Offset.zero) * r;
    final side = (10 * r).roundToDouble();
    final stroke = r.roundToDouble().clamp(1, double.infinity).toDouble();
    final left = (global.dx + (size.width * r - side) / 2).roundToDouble();
    final top = (global.dy + (size.height * r - side) / 2).roundToDouble();
    final canvas = context.canvas
      ..save()
      ..translate(offset.dx - global.dx / r, offset.dy - global.dy / r)
      ..scale(1 / r);
    final paint = Paint()
      ..color = _color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    final half = stroke / 2;
    final radius = Radius.circular(_rounded ? (1.5 * r).roundToDouble() : 0);
    Rect square(double l, double t, double s) =>
        Rect.fromLTWH(l + half, t + half, s - stroke, s - stroke);
    switch (_glyph) {
      case _Glyph.minimize:
        final y = top + (side / 2).roundToDouble() - half;
        canvas.drawLine(Offset(left, y), Offset(left + side, y), paint);
      case _Glyph.maximize:
        canvas.drawRRect(
          RRect.fromRectAndRadius(square(left, top, side), radius),
          paint,
        );
      case _Glyph.restore:
        // The front window, and the one behind it showing above and to the right.
        final gap = (2 * r).roundToDouble();
        final front = side - gap;
        canvas.drawRRect(
          RRect.fromRectAndRadius(square(left, top + gap, front), radius),
          paint,
        );
        final back = Path()
          ..moveTo(left + gap + half, top + gap)
          ..lineTo(left + gap + half, top + half + radius.x)
          ..arcToPoint(
            Offset(left + gap + half + radius.x, top + half),
            radius: radius,
          )
          ..lineTo(left + side - half - radius.x, top + half)
          ..arcToPoint(
            Offset(left + side - half, top + half + radius.x),
            radius: radius,
          )
          ..lineTo(left + side - half, top + side - gap - half)
          ..lineTo(left + side - gap, top + side - gap - half);
        canvas.drawPath(back, paint);
      case _Glyph.close:
        paint.strokeCap = StrokeCap.square;
        canvas.drawLine(
          Offset(left + half, top + half),
          Offset(left + side - half, top + side - half),
          paint,
        );
        canvas.drawLine(
          Offset(left + side - half, top + half),
          Offset(left + half, top + side - half),
          paint,
        );
    }
    canvas.restore();
  }
}

/// Tells the runner where the maximize button is whenever it moves (Windows 11).
class _MaximizeReporter extends SingleChildRenderObjectWidget {
  const _MaximizeReporter({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderReporter();
}

class _RenderReporter extends RenderProxyBox {
  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!attached || !hasSize) return;
      WindowChrome._reportMaximize(
        (localToGlobal(Offset.zero) & size) * _ratio(),
      );
    });
  }

  double _ratio() {
    final views = WidgetsBinding.instance.platformDispatcher.views;
    return views.isEmpty ? 1 : views.first.devicePixelRatio;
  }

  @override
  void detach() {
    WindowChrome._reportMaximize(null);
    super.detach();
  }
}

extension on Rect {
  Rect operator *(double f) =>
      Rect.fromLTRB(left * f, top * f, right * f, bottom * f);
}

/// Adwaita's window buttons: a round 24 px button on a faint fill, a symbolic glyph.
class _GtkButton extends StatefulWidget {
  const _GtkButton(this.button);
  final _Button button;

  @override
  State<_GtkButton> createState() => _GtkButtonState();
}

class _GtkButtonState extends State<_GtkButton> {
  bool _hover = false;
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final label = AppPalette.of(context).label;
    final focused = WindowChrome.focused.value;
    final alpha = _down ? 0.28 : (_hover ? 0.15 : 0.1);
    return Tooltip(
      message: _tooltip(widget.button),
      waitDuration: const Duration(milliseconds: 600),
      child: Semantics(
        button: true,
        label: _tooltip(widget.button),
        child: MouseRegion(
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() {
            _hover = false;
            _down = false;
          }),
          child: Listener(
            onPointerDown: (e) {
              if (e.buttons == kPrimaryButton) setState(() => _down = true);
            },
            onPointerCancel: (_) => setState(() => _down = false),
            onPointerUp: (_) {
              if (!_down) return;
              setState(() => _down = false);
              unawaited(_press(widget.button));
            },
            child: SizedBox(
              width: WindowChrome._gtkSlot,
              height: WindowChrome.height,
              child: Center(
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: label.withValues(
                      alpha: focused || _hover ? alpha : alpha * 0.6,
                    ),
                  ),
                  child: CustomPaint(
                    painter: _GtkGlyph(
                      widget.button,
                      WindowChrome.maximized.value,
                      label.withValues(alpha: focused || _hover ? 1 : 0.5),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GtkGlyph extends CustomPainter {
  _GtkGlyph(this.button, this.maximized, this.color);
  final _Button button;
  final bool maximized;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    switch (button) {
      case _Button.minimize:
        canvas.drawLine(
          c + const Offset(-4, 3.5),
          c + const Offset(4, 3.5),
          stroke,
        );
      case _Button.maximize:
        if (maximized) {
          // Restore: two overlapping squares.
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: c + const Offset(-1, 1),
                width: 6.5,
                height: 6.5,
              ),
              const Radius.circular(1),
            ),
            stroke,
          );
          final back = Path()
            ..moveTo(c.dx - 1.5, c.dy - 3.5)
            ..lineTo(c.dx + 3.5, c.dy - 3.5)
            ..lineTo(c.dx + 3.5, c.dy + 1.5);
          canvas.drawPath(back, stroke);
        } else {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: c, width: 8, height: 8),
              const Radius.circular(1),
            ),
            stroke,
          );
        }
      case _Button.close:
        canvas.drawLine(
          c + const Offset(-3.5, -3.5),
          c + const Offset(3.5, 3.5),
          stroke,
        );
        canvas.drawLine(
          c + const Offset(3.5, -3.5),
          c + const Offset(-3.5, 3.5),
          stroke,
        );
    }
  }

  @override
  bool shouldRepaint(_GtkGlyph old) =>
      old.button != button || old.maximized != maximized || old.color != color;
}
