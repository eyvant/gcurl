// Previews the Android adaptive icon under common launcher masks.
//   flutter test tool/icon/preview_adaptive_test.dart  →  build/adaptive_preview.png
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<ui.Image> _load(String path) async {
  final codec = await ui.instantiateImageCodec(File(path).readAsBytesSync());
  return (await codec.getNextFrame()).image;
}

void main() {
  test('adaptive preview', () async {
    final bg = await _load('assets/brand/app_icon_background.png');
    final fg = await _load('assets/brand/app_icon_foreground.png');
    const cell = 300.0, pad = 30.0;
    // Masks are applied to the central 72/108 of the layers.
    final masks = <Path Function(Rect)>[
      (r) => Path()..addOval(r), // circle
      (r) => Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular(r.width * 0.3))), // squircle-ish
      (r) => Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular(r.width * 0.12))), // rounded square
      (r) => Path() // teardrop
        ..addRRect(RRect.fromRectAndCorners(r,
            topLeft: Radius.circular(r.width / 2),
            topRight: Radius.circular(r.width / 2),
            bottomLeft: Radius.circular(r.width / 2),
            bottomRight: Radius.circular(r.width * 0.1))),
    ];
    final w = (cell + pad) * masks.length + pad, h = cell + pad * 2;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xffeef1f5));
    for (var i = 0; i < masks.length; i++) {
      final dst = Rect.fromLTWH(pad + i * (cell + pad), pad, cell, cell);
      // Full layer = dst scaled by 108/72 around its centre.
      final layer = Rect.fromCenter(center: dst.center, width: cell * 1.5, height: cell * 1.5);
      c.save();
      c.clipPath(masks[i](dst));
      final src = Rect.fromLTWH(0, 0, bg.width.toDouble(), bg.height.toDouble());
      final p = Paint()..filterQuality = FilterQuality.high;
      c.drawImageRect(bg, src, layer, p);
      c.drawImageRect(fg, src, layer, p);
      c.restore();
    }
    final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File('build/adaptive_preview.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}
