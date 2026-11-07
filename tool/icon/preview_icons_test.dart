// Renders a side-by-side comparison of the icon variants at several sizes.
//   flutter test tool/icon/preview_icons_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'icon_painter.dart';

void _rounded(Canvas c, Rect r, IconVariant v) {
  c.save();
  c.clipRRect(RRect.fromRectAndRadius(r, Radius.circular(r.width * 0.225)));
  c.translate(r.left, r.top);
  paintIcon(c, r.width, v);
  c.restore();
}

void main() {
  test('preview', () async {
    const cell = 420.0, big = 320.0;
    final variants = IconVariant.values;
    final w = cell * variants.length, h = 640.0;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    // Light half on top, dark strip at the bottom for small sizes.
    c.drawRect(Rect.fromLTWH(0, 0, w, 430), Paint()..color = const Color(0xfff7f8fa));
    c.drawRect(Rect.fromLTWH(0, 430, w, h - 430), Paint()..color = const Color(0xff11151d));
    for (var i = 0; i < variants.length; i++) {
      final x = i * cell + (cell - big) / 2;
      _rounded(c, Rect.fromLTWH(x, 50, big, big), variants[i]);
      var sx = i * cell + 60.0;
      for (final sz in [96.0, 48.0, 32.0, 16.0]) {
        _rounded(c, Rect.fromLTWH(sx, 480 + (96 - sz) / 2, sz, sz), variants[i]);
        sx += sz + 28;
      }
    }
    final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File('build/icon_preview.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}
