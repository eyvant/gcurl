import 'dart:math' as math;
import 'dart:ui';

/// Icon variants built around the `>_` prompt.
enum IconVariant {
  /// Frosted terminal window with traffic lights; mint cursor.
  glass,

  /// Prompt plus signal arcs (a request going out); mint cursor.
  signal,

  /// The cursor curls up into an arrow — "curl", sending a request.
  curl,

  /// Solid white window with traffic lights and a dark `>_` screen.
  window,

  /// Just a bold white `>_` on a bright blue gradient.
  prompt,

  /// The brand mark: flat white `g` and curved arrow, no shadows, on a blue
  /// gradient.
  flat,
}

/// Paints the gcurl icon full-bleed into a square of [size].
///
/// [background] / [foreground] select the layers (Android adaptive icons
/// need them separately).
void paintIcon(Canvas c, double size, IconVariant v,
    {bool background = true, bool foreground = true}) {
  final s = size;
  Offset p(double x, double y) => Offset(x * s, y * s);
  final full = Offset.zero & Size(s, s);

  if (background && v == IconVariant.flat) {
    c.drawRect(
      full,
      Paint()
        ..shader = Gradient.linear(p(0, 0), p(1, 1), const [
          Color(0xff1a9dff),
          Color(0xff0a50f5),
          Color(0xff0422c0),
        ], const [0, 0.5, 1]),
    );
  } else if (background && v == IconVariant.prompt) {
    // Brighter, flatter plate: sky blue top-left to deep blue bottom-right.
    c.drawRect(
      full,
      Paint()
        ..shader = Gradient.linear(p(0, 0), p(1, 1), const [
          Color(0xff2dbaff),
          Color(0xff0d5cff),
          Color(0xff0334d0),
        ], const [0, 0.55, 1]),
    );
  } else if (background) {
    c.drawRect(
      full,
      Paint()
        ..shader = Gradient.linear(p(0, 0), p(1, 1), const [
          Color(0xff35c8ff),
          Color(0xff0b6cff),
          Color(0xff2a2fd8),
        ], const [0, 0.52, 1]),
    );
    // Top-left sheen and bottom shade give the plate some depth.
    c.drawRect(
      full,
      Paint()
        ..shader = Gradient.radial(p(0.18, 0.08), s * 0.85, const [
          Color(0x40ffffff),
          Color(0x00ffffff),
        ]),
    );
    c.drawRect(
      full,
      Paint()
        ..shader = Gradient.linear(p(0, 0.55), p(0, 1), const [
          Color(0x00000000),
          Color(0x22000830),
        ]),
    );
  }

  if (!foreground) return;
  switch (v) {
    case IconVariant.glass:
      _glass(c, s, p);
    case IconVariant.signal:
      _signal(c, s, p);
    case IconVariant.curl:
      _curl(c, s, p);
    case IconVariant.window:
      _window(c, s, p);
    case IconVariant.prompt:
      _prompt(c, s, p);
    case IconVariant.flat:
      _flat(c, s);
  }
}

Paint _stroke(double w, Color color) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..strokeWidth = w;

/// White glyph with a soft navy drop shadow.
void _glyph(Canvas c, double s, Path path, double w) {
  c.save();
  c.translate(0, s * 0.014);
  c.drawPath(
    path,
    _stroke(w, const Color(0x5a061a6e))..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.016),
  );
  c.restore();
  c.drawPath(path, _stroke(w, const Color(0xffffffff)));
}

/// Mint→cyan accent stroke with a glow, for the cursor.
void _accent(Canvas c, double s, Path path, double w, Offset from, Offset to) {
  c.drawPath(
    path,
    _stroke(w * 1.15, const Color(0x9946e6ff))..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.03),
  );
  c.drawPath(
    path,
    _stroke(w, const Color(0xffffffff))
      ..shader = Gradient.linear(from, to, const [Color(0xff9bffe4), Color(0xff4fe3ff)]),
  );
}

Path _line(Offset a, Offset b) => Path()
  ..moveTo(a.dx, a.dy)
  ..lineTo(b.dx, b.dy);

Path _chevron(Offset a, Offset b, Offset cc) => Path()
  ..moveTo(a.dx, a.dy)
  ..lineTo(b.dx, b.dy)
  ..lineTo(cc.dx, cc.dy);

void _glass(Canvas c, double s, Offset Function(double, double) p) {
  final panel = RRect.fromRectAndRadius(Rect.fromPoints(p(0.14, 0.2), p(0.86, 0.8)), Radius.circular(s * 0.075));
  // Panel shadow, frosted fill, hairline rim.
  c.drawRRect(
    panel.shift(Offset(0, s * 0.02)),
    Paint()
      ..color = const Color(0x33041a6a)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.035),
  );
  c.drawRRect(
    panel,
    Paint()
      ..shader = Gradient.linear(p(0.14, 0.2), p(0.86, 0.8), const [
        Color(0x40ffffff),
        Color(0x1cffffff),
      ]),
  );
  c.drawRRect(panel, _stroke(s * 0.007, const Color(0x66ffffff)));
  // Title bar.
  c.drawLine(p(0.14, 0.325), p(0.86, 0.325), _stroke(s * 0.004, const Color(0x40ffffff))..strokeCap = StrokeCap.butt);
  const dots = [Color(0xffff6b6b), Color(0xffffc94d), Color(0xff4ade80)];
  for (var i = 0; i < 3; i++) {
    c.drawCircle(p(0.215 + i * 0.058, 0.263), s * 0.019, Paint()..color = dots[i]);
  }
  final w = s * 0.07;
  _glyph(c, s, _chevron(p(0.27, 0.435), p(0.395, 0.545), p(0.27, 0.655)), w);
  _accent(c, s, _line(p(0.47, 0.655), p(0.67, 0.655)), w, p(0.47, 0.655), p(0.67, 0.655));
}

void _signal(Canvas c, double s, Offset Function(double, double) p) {
  final w = s * 0.088;
  _glyph(c, s, _chevron(p(0.21, 0.37), p(0.39, 0.53), p(0.21, 0.69)), w);
  _accent(c, s, _line(p(0.48, 0.69), p(0.69, 0.69)), w, p(0.48, 0.69), p(0.69, 0.69));
  final center = p(0.53, 0.53);
  for (final (r, a) in [(0.15, 0xeeffffff), (0.255, 0x99ffffff)]) {
    final arc = Path()
      ..addArc(Rect.fromCircle(center: center, radius: r * s), -math.pi * 0.47, math.pi * 0.44);
    c.drawPath(arc, _stroke(s * 0.058, Color(a)));
  }
}

void _curl(Canvas c, double s, Offset Function(double, double) p) {
  final w = s * 0.085;
  _glyph(c, s, _chevron(p(0.19, 0.36), p(0.37, 0.52), p(0.19, 0.68)), w);

  // Cursor runs right, then curls up into an arrow.
  final start = p(0.46, 0.68);
  final c1 = p(0.70, 0.68);
  final c2 = p(0.80, 0.60);
  final tip = p(0.79, 0.36);
  final curl = Path()
    ..moveTo(start.dx, start.dy)
    ..lineTo(p(0.56, 0.68).dx, p(0.56, 0.68).dy)
    ..cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, tip.dx, tip.dy);
  // Arrowhead along the curve's end tangent (c2 → tip).
  final dir = tip - c2;
  final ang = math.atan2(dir.dy, dir.dx);
  final len = s * 0.1;
  Offset back(double da) => tip - Offset(math.cos(ang + da), math.sin(ang + da)) * len;
  final head = Path()
    ..moveTo(back(0.75).dx, back(0.75).dy)
    ..lineTo(tip.dx, tip.dy)
    ..lineTo(back(-0.75).dx, back(-0.75).dy);
  final all = Path()
    ..addPath(curl, Offset.zero)
    ..addPath(head, Offset.zero);
  _accent(c, s, all, w, start, tip);
}

void _window(Canvas c, double s, Offset Function(double, double) p) {
  // Window: centred, a little wider than tall.
  final win = RRect.fromRectAndRadius(Rect.fromPoints(p(0.16, 0.21), p(0.84, 0.79)), Radius.circular(s * 0.08));
  c.drawRRect(
    win.shift(Offset(0, s * 0.022)),
    Paint()
      ..color = const Color(0x4d04135a)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.04),
  );
  c.drawRRect(
    win,
    Paint()
      ..shader = Gradient.linear(p(0.5, 0.21), p(0.5, 0.79), const [
        Color(0xffffffff),
        Color(0xffe8eef9),
      ]),
  );
  // Traffic lights.
  const dots = [Color(0xffff4b4b), Color(0xfffdb92c), Color(0xff1fc777)];
  for (var i = 0; i < 3; i++) {
    c.drawCircle(p(0.245 + i * 0.077, 0.285), s * 0.03, Paint()..color = dots[i]);
  }
  // Dark terminal screen.
  final screen = RRect.fromRectAndRadius(Rect.fromPoints(p(0.2, 0.355), p(0.8, 0.75)), Radius.circular(s * 0.045));
  c.drawRRect(
    screen,
    Paint()
      ..shader = Gradient.linear(p(0.2, 0.355), p(0.8, 0.75), const [
        Color(0xff24325a),
        Color(0xff1a2443),
      ]),
  );
  // Prompt.
  final w = s * 0.05;
  final white = _stroke(w, const Color(0xffffffff));
  c.drawPath(_chevron(p(0.29, 0.465), p(0.385, 0.545), p(0.29, 0.625)), white);
  c.drawPath(_line(p(0.45, 0.625), p(0.585, 0.625)), white);
}

/// The brand mark in flat white. Coordinates are on a 1024 grid, traced from
/// `assets/brand/source/gcurl_icon.webp`.
void _flat(Canvas c, double s) {
  final g = Path()
    ..fillType = PathFillType.evenOdd
    ..moveTo(530, 322)
    ..lineTo(530, 303)
    ..quadraticBezierTo(530, 293, 540, 293)
    ..lineTo(618, 293)
    ..quadraticBezierTo(628, 293, 628, 303)
    ..lineTo(628, 590)
    ..cubicTo(628, 720, 530, 797, 395, 797)
    ..cubicTo(290, 797, 220, 755, 185, 692)
    ..quadraticBezierTo(179, 681, 191, 677)
    ..lineTo(270, 645)
    ..quadraticBezierTo(281, 641, 287, 651)
    ..cubicTo(310, 688, 345, 703, 395, 703)
    ..cubicTo(470, 703, 522, 665, 522, 590)
    ..lineTo(522, 585)
    ..quadraticBezierTo(522, 576, 514, 582)
    ..cubicTo(480, 607, 445, 622, 405, 622)
    ..cubicTo(295, 622, 202, 550, 202, 452)
    ..cubicTo(202, 355, 295, 283, 405, 283)
    ..cubicTo(455, 283, 498, 297, 530, 322)
    ..close()
    ..addOval(Rect.fromCenter(center: const Offset(418, 452), width: 210, height: 174));

  final arrow = Path()
    ..moveTo(381, 238)
    ..cubicTo(450, 180, 535, 153, 625, 153)
    ..cubicTo(790, 153, 912, 280, 909, 463)
    ..lineTo(968, 463)
    ..quadraticBezierTo(985, 463, 975, 480)
    ..lineTo(860, 620)
    ..quadraticBezierTo(847, 633, 834, 620)
    ..lineTo(719, 484)
    ..quadraticBezierTo(708, 463, 725, 463)
    ..lineTo(806, 463)
    ..cubicTo(808, 320, 715, 205, 580, 205)
    ..cubicTo(510, 205, 450, 218, 388, 245)
    ..quadraticBezierTo(377, 248, 381, 238)
    ..close();

  final white = Paint()..color = const Color(0xffffffff);
  c.save();
  c.scale(s / 1024);
  c.drawPath(g, white);
  c.drawPath(arrow, white);
  c.restore();
}

void _prompt(Canvas c, double s, Offset Function(double, double) p) {
  final w = s * 0.088;
  final path = Path()
    ..addPath(_chevron(p(0.23, 0.30), p(0.415, 0.465), p(0.23, 0.63)), Offset.zero)
    ..addPath(_line(p(0.505, 0.63), p(0.775, 0.63)), Offset.zero);
  _glyph(c, s, path, w);
}
