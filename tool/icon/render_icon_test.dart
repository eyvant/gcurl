// Renders every app-icon PNG.
//
//   flutter test tool/icon/render_icon_test.dart
//   dart run flutter_launcher_icons
//
// The icon comes either from master artwork ([sourceImage]: a rounded blue
// square on a white page, which gets cropped and masked) or, when that is
// null, from a code-drawn [variant] in icon_painter.dart.
// To compare the code-drawn variants: flutter test tool/icon/preview_icons_test.dart
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'icon_painter.dart';

/// Master artwork; set to null to use [variant] instead.
// ignore: unnecessary_nullable_for_final_variable_declarations
const String? sourceImage = 'assets/brand/source/gcurl_icon.webp';

/// Code-drawn variant used when [sourceImage] is null.
const variant = IconVariant.prompt;

const _out = 'assets/brand';

/// An icon source: paints the square icon full-bleed, and knows its corners.
abstract class _Icon {
  /// Full-bleed square into [r] (no transparency).
  void full(Canvas c, Rect r);

  /// Rounded icon into [r], corners transparent.
  void rounded(Canvas c, Rect r);

  /// Background layer only (Android adaptive).
  void background(Canvas c, Rect r);

  /// Foreground layer for Android adaptive icons, inside the safe zone.
  void foreground(Canvas c, Rect r);
}

class _PainterIcon implements _Icon {
  static const corner = 0.225;

  void _at(Canvas c, Rect r, {bool bg = true, bool fg = true}) {
    c.save();
    c.translate(r.left, r.top);
    paintIcon(c, r.width, variant, background: bg, foreground: fg);
    c.restore();
  }

  @override
  void full(Canvas c, Rect r) => _at(c, r);

  @override
  void rounded(Canvas c, Rect r) {
    c.save();
    c.clipRRect(RRect.fromRectAndRadius(r, Radius.circular(r.width * corner)));
    _at(c, r);
    c.restore();
  }

  @override
  void background(Canvas c, Rect r) => _at(c, r, fg: false);

  @override
  void foreground(Canvas c, Rect r) => _at(c, _centered(r, 0.68), bg: false);
}

class _ImageIcon implements _Icon {
  _ImageIcon(this.art, this.square, this.radius, this.gradStart, this.gradEnd);

  final ui.Image art;
  final Rect square; // the rounded square inside the artwork
  final double radius; // its corner radius, artwork pixels
  final Color gradStart, gradEnd; // sampled plate colours

  static Future<_ImageIcon> load(String path) async {
    final codec = await ui.instantiateImageCodec(File(path).readAsBytesSync());
    final art = (await codec.getNextFrame()).image;
    final w = art.width, h = art.height;
    final px = (await art.toByteData(format: ui.ImageByteFormat.rawRgba))!;

    // Saturated blue = icon body (ignores the white page and grey shadow).
    bool body(int x, int y) {
      final i = (y * w + x) * 4;
      return px.getUint8(i + 2) - px.getUint8(i) > 60;
    }

    int scanX(int y, int from, int step) {
      for (var x = from; x >= 0 && x < w; x += step) {
        if (body(x, y)) return x;
      }
      throw StateError('icon edge not found');
    }

    int scanY(int x, int from, int step) {
      for (var y = from; y >= 0 && y < h; y += step) {
        if (body(x, y)) return y;
      }
      throw StateError('icon edge not found');
    }

    // Straight edges: scan through the middle row and column.
    final left = scanX(h ~/ 2, 0, 1), right = scanX(h ~/ 2, w - 1, -1);
    final top = scanY(w ~/ 2, 0, 1), bottom = scanY(w ~/ 2, h - 1, -1);
    final bounds = Rect.fromLTRB(left.toDouble(), top.toDouble(), right + 1.0, bottom + 1.0);
    // Artwork can be a few pixels off square: crop a centred square instead
    // of stretching (the mask redraws the edges).
    final side = math.min(bounds.width, bounds.height);
    final square = Rect.fromCenter(center: bounds.center, width: side, height: side);

    // Corner radius from the diagonal gap at the top-left corner.
    var d = 0;
    while (!body(left + d, top + d)) {
      d++;
    }
    final radius = d / (1 - 1 / math.sqrt2);

    Color sample(double fx, double fy) {
      final x = (square.left + square.width * fx).round();
      final y = (square.top + square.height * fy).round();
      final i = (y * w + x) * 4;
      return Color.fromARGB(255, px.getUint8(i), px.getUint8(i + 1), px.getUint8(i + 2));
    }

    // ignore: avoid_print
    print('artwork ${w}x$h  square $square  radius ${radius.toStringAsFixed(1)}');
    return _ImageIcon(art, square, radius, sample(0.06, 0.30), sample(0.88, 0.88));
  }

  Paint _gradient(Rect r) => Paint()
    ..shader = LinearGradient(
      begin: const Alignment(-0.8, -0.8),
      end: const Alignment(0.8, 0.8),
      colors: [gradStart, gradEnd],
    ).createShader(r);

  @override
  void rounded(Canvas c, Rect r) {
    final k = r.width / square.width;
    // Pull the mask in ~1.5 artwork px so no white fringe survives.
    c.save();
    c.clipRRect(RRect.fromRectAndRadius(r.deflate(1.5 * k), Radius.circular((radius - 1.5) * k)));
    c.drawImageRect(art, square, r, Paint()..filterQuality = FilterQuality.high);
    c.restore();
  }

  @override
  void full(Canvas c, Rect r) {
    c.drawRect(r, _gradient(r));
    rounded(c, r);
  }

  @override
  void background(Canvas c, Rect r) => c.drawRect(r, _gradient(r));

  @override
  void foreground(Canvas c, Rect r) {
    // The glyph can't be separated from the plate, so the whole artwork goes
    // in the safe zone with its edge faded into the background layer.
    final body = _centered(r, 0.70);
    final k = body.width / square.width;
    c.saveLayer(r, Paint());
    rounded(c, body);
    c.drawRRect(
      RRect.fromRectAndRadius(body, Radius.circular(radius * k)),
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = const RadialGradient(
          colors: [Colors.white, Colors.white, Color(0x00ffffff)],
          stops: [0, 0.82, 1],
        ).createShader(body.inflate(body.width * 0.06)),
    );
    c.restore();
  }
}

Rect _centered(Rect r, double scale) =>
    Rect.fromCenter(center: r.center, width: r.width * scale, height: r.height * scale);

Future<void> _write(String name, int size, void Function(Canvas c, Rect r) draw) async {
  final rec = ui.PictureRecorder();
  draw(Canvas(rec), Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()));
  final img = await rec.endRecording().toImage(size, size);
  final png = (await img.toByteData(format: ui.ImageByteFormat.png))!;
  File('$_out/$name')
    ..createSync(recursive: true)
    ..writeAsBytesSync(Uint8List.view(png.buffer));
}

Future<ui.Image> _image(int size, void Function(Canvas c, Rect r) draw) {
  final rec = ui.PictureRecorder();
  draw(Canvas(rec), Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()));
  return rec.endRecording().toImage(size, size);
}

/// High-quality downscale: halve repeatedly (each step averages 2×2 pixels),
/// then one final resample to [size].
Future<ui.Image> _downscale(ui.Image src, int size) async {
  var img = src;
  while (img.width ~/ 2 >= size) {
    final half = img.width ~/ 2;
    final from = img;
    img = await _image(half, (c, r) => c.drawImageRect(
        from, Rect.fromLTWH(0, 0, from.width.toDouble(), from.height.toDouble()), r,
        Paint()..filterQuality = FilterQuality.medium));
  }
  if (img.width == size) return img;
  final from = img;
  return _image(size, (c, r) => c.drawImageRect(
      from, Rect.fromLTWH(0, 0, from.width.toDouble(), from.height.toDouble()), r,
      Paint()..filterQuality = FilterQuality.high));
}

/// Windows .ico with one PNG image per size, so Windows never has to scale
/// (taskbar 24–48 px, title bar 16–32 px, Explorer up to 256 px).
Future<void> _writeIco(String path, _Icon icon) async {
  const sizes = [16, 20, 24, 32, 40, 48, 64, 72, 96, 128, 256];
  final master = await _image(1024, icon.rounded);
  final pngs = <Uint8List>[];
  for (final s in sizes) {
    final img = await _downscale(master, s);
    final data = (await img.toByteData(format: ui.ImageByteFormat.png))!;
    pngs.add(Uint8List.view(data.buffer, data.offsetInBytes, data.lengthInBytes));
  }
  final out = BytesBuilder();
  final header = ByteData(6)
    ..setUint16(0, 0, Endian.little)
    ..setUint16(2, 1, Endian.little) // type: icon
    ..setUint16(4, sizes.length, Endian.little);
  out.add(header.buffer.asUint8List());
  var offset = 6 + 16 * sizes.length;
  for (var i = 0; i < sizes.length; i++) {
    final e = ByteData(16)
      ..setUint8(0, sizes[i] >= 256 ? 0 : sizes[i])
      ..setUint8(1, sizes[i] >= 256 ? 0 : sizes[i])
      ..setUint16(4, 1, Endian.little) // planes
      ..setUint16(6, 32, Endian.little) // bpp
      ..setUint32(8, pngs[i].length, Endian.little)
      ..setUint32(12, offset, Endian.little);
    out.add(e.buffer.asUint8List());
    offset += pngs[i].length;
  }
  for (final p in pngs) {
    out.add(p);
  }
  File(path).writeAsBytesSync(out.toBytes());
}

void main() {
  test('render icons', () async {
    final _Icon icon = sourceImage != null ? await _ImageIcon.load(sourceImage!) : _PainterIcon();

    // Windows, web, Android legacy.
    await _write('app_icon.png', 1024, icon.rounded);
    // In-app logo (bundled asset).
    await _write('app_icon_256.png', 256, icon.rounded);
    // iOS: square and opaque; the OS applies its own mask.
    await _write('app_icon_full_bleed.png', 1024, icon.full);
    // macOS: body ≈ 80% of the canvas on Apple's icon grid.
    await _write('app_icon_macos.png', 1024, (c, r) => icon.rounded(c, _centered(r, 0.805)));
    // Android adaptive layers.
    await _write('app_icon_background.png', 1024, icon.background);
    await _write('app_icon_foreground.png', 1024, icon.foreground);
    // Windows: multi-size .ico (flutter_launcher_icons only writes 256 px).
    await _writeIco('windows/runner/resources/app_icon.ico', icon);
  });
}
