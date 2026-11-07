import 'package:flutter/material.dart';

/// The app icon as a widget. Rendered from the master artwork by
/// tool/icon/render_icon_test.dart.
class AppMark extends StatelessWidget {
  const AppMark({super.key, this.size = 32});
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/brand/app_icon_256.png',
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
        semanticLabel: 'gcurl',
      );
}
