import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'desktop/window_chrome.dart';
import 'desktop/window_setup.dart';
import 'ui/design.dart';
import 'ui/home_page.dart';

const _themeKey = 'gcurl.theme';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await setupWindow();
  ThemeMode mode = ThemeMode.system;
  try {
    final prefs = await SharedPreferences.getInstance();
    mode = ThemeMode.values.asNameMap()[prefs.getString(_themeKey)] ?? ThemeMode.system;
  } catch (_) {}
  runApp(GcurlApp(initialThemeMode: mode));
}

class GcurlApp extends StatefulWidget {
  const GcurlApp({super.key, this.initialThemeMode = ThemeMode.system});
  final ThemeMode initialThemeMode;

  @override
  State<GcurlApp> createState() => _GcurlAppState();
}

class _GcurlAppState extends State<GcurlApp> {
  late ThemeMode _mode = widget.initialThemeMode;

  void _toggle(bool currentlyDark) {
    setState(() => _mode = currentlyDark ? ThemeMode.light : ThemeMode.dark);
    SharedPreferences.getInstance()
        .then((p) => p.setString(_themeKey, _mode.name))
        .catchError((_) => false);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'gcurl',
      debugShowCheckedModeBanner: false,
      themeMode: _mode,
      theme: AppDesign.theme(Brightness.light),
      darkTheme: AppDesign.theme(Brightness.dark),
      // The caption buttons, over every page and dialog.
      builder: (context, child) => WindowFrame(child: child!),
      home: Builder(builder: (context) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        return HomePage(isDark: dark, onToggleTheme: () => _toggle(dark));
      }),
    );
  }
}
