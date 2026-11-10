import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';

import 'brand.dart';

// gcurl design system — adapted from Eyvant's "calm cards, clear signals":
// a cool near-white canvas, white rounded cards with a hairline border and a
// soft lift, one confident blue for every action, the platform UI face, and
// SF Symbols-style glyphs. Status colours carry HTTP meaning only.

@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.canvas,
    required this.sidebar,
    required this.surface,
    required this.raised,
    required this.fill,
    required this.fillStrong,
    required this.border,
    required this.separator,
    required this.label,
    required this.secondaryLabel,
    required this.tertiaryLabel,
    required this.accent,
    required this.danger,
    required this.success,
    required this.warning,
    required this.indigo,
    required this.teal,
    required this.code,
    required this.cardShadow,
    required this.tintAlpha,
  });

  final Color canvas, sidebar, surface, raised, fill, fillStrong;
  final Color border, separator;
  final Color label, secondaryLabel, tertiaryLabel;
  final Color accent, danger, success, warning, indigo, teal;

  /// Background for code / response blocks.
  final Color code;
  final Color cardShadow;
  final double tintAlpha;

  static const light = AppPalette(
    canvas: Color(0xfff7f8fa),
    sidebar: Color(0xffffffff),
    surface: Color(0xffffffff),
    raised: Color(0xffffffff),
    fill: Color(0xfff8f9fb),
    fillStrong: Color(0xffeef1f5),
    border: Color(0xffe7ebf0),
    separator: Color(0xffedf0f5),
    label: Color(0xff111827),
    secondaryLabel: Color(0xff667085),
    tertiaryLabel: Color(0xff98a2b3),
    accent: Color(0xff0a74ff),
    danger: Color(0xffdc2f3a),
    success: Color(0xff12a150),
    warning: Color(0xffc76a06),
    indigo: Color(0xff5b5bd6),
    teal: Color(0xff0e9384),
    code: Color(0xfff8f9fb),
    cardShadow: Color(0x0b0f172a),
    tintAlpha: 0.1,
  );

  static const dark = AppPalette(
    canvas: Color(0xff0b0e14),
    sidebar: Color(0xff11151d),
    surface: Color(0xff151a23),
    raised: Color(0xff1b212c),
    fill: Color(0xff1d2430),
    fillStrong: Color(0xff262e3b),
    border: Color(0xff252d3a),
    separator: Color(0xff222a36),
    label: Color(0xfff1f5f9),
    secondaryLabel: Color(0xff9aa6b8),
    tertiaryLabel: Color(0xff647084),
    accent: Color(0xff3d94ff),
    danger: Color(0xffff5c64),
    success: Color(0xff34d17a),
    warning: Color(0xfffbbf24),
    indigo: Color(0xff8183f4),
    teal: Color(0xff2dd4bf),
    code: Color(0xff10141c),
    cardShadow: Color(0x00000000),
    tintAlpha: 0.18,
  );

  static AppPalette of(BuildContext context) =>
      Theme.of(context).extension<AppPalette>() ??
      (Theme.of(context).brightness == Brightness.dark ? dark : light);

  Color tint(Color c) => c.withValues(alpha: tintAlpha);

  /// HTTP status → semantic colour.
  Color status(int code) => code == 0
      ? danger
      : code < 300
          ? success
          : code < 400
              ? accent
              : code < 500
                  ? warning
                  : danger;

  Color method(String m) => switch (m) {
        'GET' => success,
        'POST' => warning,
        'PUT' => accent,
        'PATCH' => indigo,
        'DELETE' => danger,
        'HEAD' => teal,
        _ => secondaryLabel,
      };

  BoxDecoration card({double radius = AppDesign.radiusCard}) => BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(color: cardShadow, blurRadius: 28, offset: const Offset(0, 8)),
          BoxShadow(color: cardShadow, blurRadius: 2, offset: const Offset(0, 1)),
        ],
      );

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(covariant AppPalette? o, double t) {
    if (o == null) return this;
    Color m(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      canvas: m(canvas, o.canvas),
      sidebar: m(sidebar, o.sidebar),
      surface: m(surface, o.surface),
      raised: m(raised, o.raised),
      fill: m(fill, o.fill),
      fillStrong: m(fillStrong, o.fillStrong),
      border: m(border, o.border),
      separator: m(separator, o.separator),
      label: m(label, o.label),
      secondaryLabel: m(secondaryLabel, o.secondaryLabel),
      tertiaryLabel: m(tertiaryLabel, o.tertiaryLabel),
      accent: m(accent, o.accent),
      danger: m(danger, o.danger),
      success: m(success, o.success),
      warning: m(warning, o.warning),
      indigo: m(indigo, o.indigo),
      teal: m(teal, o.teal),
      code: m(code, o.code),
      cardShadow: m(cardShadow, o.cardShadow),
      tintAlpha: ui.lerpDouble(tintAlpha, o.tintAlpha, t)!,
    );
  }
}

/// The symbol vocabulary; pages use these instead of picking icons ad hoc.
abstract final class AppIcons {
  static const send = CupertinoIcons.paperplane_fill;
  static const stop = CupertinoIcons.stop_fill;
  static const add = CupertinoIcons.add;
  static const import = CupertinoIcons.arrow_down_doc;
  static const terminal = CupertinoIcons.chevron_left_slash_chevron_right;
  static const copy = CupertinoIcons.doc_on_doc;
  static const close = CupertinoIcons.xmark;
  static const clear = CupertinoIcons.xmark_circle_fill;
  static const delete = CupertinoIcons.trash;
  static const rename = CupertinoIcons.pencil;
  static const search = CupertinoIcons.search;
  static const history = CupertinoIcons.clock;
  static const sidebar = CupertinoIcons.sidebar_left;
  static const sun = CupertinoIcons.sun_max;
  static const moon = CupertinoIcons.moon;
  static const timer = CupertinoIcons.timer;
  static const size = CupertinoIcons.cube_box;
  static const link = CupertinoIcons.link;
  static const wand = CupertinoIcons.wand_stars;
  static const visible = CupertinoIcons.eye;
  static const hidden = CupertinoIcons.eye_slash;
  static const info = CupertinoIcons.info_circle_fill;
  static const warning = CupertinoIcons.exclamationmark_triangle_fill;
  static const error = CupertinoIcons.exclamationmark_circle_fill;
  static const check = CupertinoIcons.checkmark_circle_fill;
  static const lock = CupertinoIcons.lock;
  static const empty = CupertinoIcons.tray;
}

abstract final class AppDesign {
  static const radiusSmall = 8.0;
  static const radiusControl = 12.0;
  static const radiusButton = 14.0;
  static const radiusCard = 20.0;
  static const radiusSheet = 22.0;

  static const gutterCompact = 16.0;
  static const gutterExpanded = 24.0;

  static const fontFallback = [
    'PingFang SC',
    'Microsoft YaHei UI',
    'Microsoft YaHei',
    'Noto Sans CJK SC',
    'Noto Sans SC',
  ];

  static const monoFamily = 'Cascadia Mono';
  static const monoFallback = [
    'Consolas',
    'SF Mono',
    'Menlo',
    'JetBrains Mono',
    'DejaVu Sans Mono',
    'Roboto Mono',
    'monospace',
    ...fontFallback,
  ];

  static TextStyle mono(BuildContext context, {double size = 13, Color? color}) =>
      TextStyle(
        fontFamily: monoFamily,
        fontFamilyFallback: monoFallback,
        fontSize: size,
        height: 1.45,
        color: color ?? AppPalette.of(context).label,
      );

  static bool isDesktop(TargetPlatform p) =>
      p == TargetPlatform.macOS || p == TargetPlatform.windows || p == TargetPlatform.linux;

  static ThemeData theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final p = dark ? AppPalette.dark : AppPalette.light;
    final desktop = isDesktop(defaultTargetPlatform);
    Color over(Color c, double a) => Color.alphaBlend(c.withValues(alpha: a), p.surface);

    final colors = ColorScheme(
      brightness: brightness,
      primary: p.accent,
      onPrimary: Colors.white,
      primaryContainer: over(p.accent, dark ? 0.22 : 0.1),
      onPrimaryContainer: dark ? const Color(0xffd3e6ff) : const Color(0xff0657c4),
      secondary: p.secondaryLabel,
      onSecondary: p.surface,
      tertiary: p.success,
      onTertiary: Colors.white,
      error: p.danger,
      onError: Colors.white,
      errorContainer: over(p.danger, dark ? 0.22 : 0.09),
      onErrorContainer: dark ? const Color(0xffffd6d8) : const Color(0xff9b1c24),
      surface: p.surface,
      onSurface: p.label,
      onSurfaceVariant: p.secondaryLabel,
      surfaceContainerLowest: p.surface,
      surfaceContainerLow: p.fill,
      surfaceContainer: p.canvas,
      surfaceContainerHigh: p.fill,
      surfaceContainerHighest: p.fillStrong,
      outline: p.tertiaryLabel,
      outlineVariant: p.border,
      shadow: const Color(0xff0f172a),
      scrim: Colors.black,
      inverseSurface: dark ? const Color(0xfff1f5f9) : const Color(0xff0f172a),
      onInverseSurface: dark ? const Color(0xff0f172a) : Colors.white,
      inversePrimary: dark ? AppPalette.light.accent : AppPalette.dark.accent,
      surfaceTint: Colors.transparent,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colors,
      fontFamilyFallback: fontFallback,
    );

    TextStyle? role(TextStyle? s, double size, FontWeight w, {double height = 1.35, Color? color}) =>
        s?.copyWith(
            fontSize: size,
            fontWeight: w,
            height: height,
            letterSpacing: 0,
            color: color,
            fontFamilyFallback: fontFallback);
    final b = base.textTheme;
    final text = b
        .copyWith(
          headlineLarge: role(b.headlineLarge, 22, FontWeight.w700, height: 1.2),
          headlineSmall: role(b.headlineSmall, 20, FontWeight.w700, height: 1.25),
          titleLarge: role(b.titleLarge, 18, FontWeight.w600),
          titleMedium: role(b.titleMedium, 15.5, FontWeight.w600),
          titleSmall: role(b.titleSmall, 14, FontWeight.w600),
          bodyLarge: role(b.bodyLarge, 15, FontWeight.w400),
          bodyMedium: role(b.bodyMedium, 14, FontWeight.w400, height: 1.45),
          bodySmall: role(b.bodySmall, 12.5, FontWeight.w400, height: 1.4, color: p.secondaryLabel),
          labelLarge: role(b.labelLarge, 14.5, FontWeight.w600),
          labelMedium: role(b.labelMedium, 12, FontWeight.w600),
          labelSmall: role(b.labelSmall, 11.5, FontWeight.w600)?.copyWith(letterSpacing: 0.4),
        )
        .apply(bodyColor: p.label, displayColor: p.label);

    final hoverTint = p.label.withValues(alpha: dark ? 0.08 : 0.06);
    final pressTint = p.label.withValues(alpha: dark ? 0.14 : 0.1);
    final pressOverlay = WidgetStateProperty.resolveWith<Color?>((s) {
      if (s.contains(WidgetState.pressed)) return pressTint;
      if (s.contains(WidgetState.hovered)) return hoverTint;
      if (s.contains(WidgetState.focused)) return p.accent.withValues(alpha: 0.14);
      return null;
    });
    final solidOverlay = WidgetStateProperty.resolveWith<Color?>((s) {
      if (s.contains(WidgetState.pressed)) return Colors.black.withValues(alpha: 0.14);
      if (s.contains(WidgetState.hovered)) return Colors.black.withValues(alpha: 0.12);
      if (s.contains(WidgetState.focused)) return Colors.white.withValues(alpha: 0.2);
      return null;
    });
    OutlineInputBorder field(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusControl),
          borderSide: BorderSide(color: c, width: w),
        );
    final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusButton));
    final controlShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusControl));
    final floatingShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: p.border),
    );
    final buttonHeight = desktop ? 40.0 : 48.0;

    return base.copyWith(
      extensions: [p],
      scaffoldBackgroundColor: p.canvas,
      canvasColor: p.canvas,
      dividerColor: p.separator,
      textTheme: text,
      // Press dims the control; no ripples.
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: pressTint,
      hoverColor: hoverTint,
      focusColor: p.accent.withValues(alpha: 0.14),
      visualDensity: desktop ? VisualDensity.compact : VisualDensity.standard,
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
        TargetPlatform.linux: CupertinoPageTransitionsBuilder(),
      }),
      appBarTheme: AppBarTheme(
        backgroundColor: p.canvas,
        foregroundColor: p.label,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
        iconTheme: IconThemeData(color: p.label, size: 20),
      ),
      dividerTheme: DividerThemeData(color: p.separator, thickness: 1, space: 1),
      iconTheme: IconThemeData(color: p.secondaryLabel, size: 20),
      listTileTheme: ListTileThemeData(
        iconColor: p.secondaryLabel,
        titleTextStyle: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        subtitleTextStyle: text.bodySmall,
        selectedColor: p.accent,
        selectedTileColor: p.tint(p.accent),
        shape: controlShape,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.label.withValues(alpha: dark ? 0.06 : 0.035),
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: desktop ? 11 : 14),
        border: field(p.border),
        enabledBorder: field(p.border),
        disabledBorder: field(p.border.withValues(alpha: 0.5)),
        focusedBorder: field(p.accent, 1.5),
        errorBorder: field(p.danger),
        focusedErrorBorder: field(p.danger, 1.5),
        hintStyle: text.bodyMedium?.copyWith(color: p.tertiaryLabel),
        helperStyle: text.bodySmall,
        errorStyle: text.bodySmall?.copyWith(color: p.danger),
        prefixIconColor: p.tertiaryLabel,
        suffixIconColor: p.secondaryLabel,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.accent,
        selectionColor: p.accent.withValues(alpha: 0.25),
        selectionHandleColor: p.accent,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: Size(64, buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          shape: buttonShape,
          textStyle: text.labelLarge,
          shadowColor: p.accent.withValues(alpha: dark ? 0 : 0.45),
          disabledBackgroundColor: p.fillStrong,
          disabledForegroundColor: p.tertiaryLabel,
        ).copyWith(
          overlayColor: solidOverlay,
          elevation: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.disabled) || s.contains(WidgetState.pressed) ? 0 : 3),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: Size(64, buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: buttonShape,
          textStyle: text.labelLarge,
          backgroundColor: p.surface,
          foregroundColor: p.label,
          side: BorderSide(color: p.border),
        ).copyWith(overlayColor: pressOverlay),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(40, 36),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          shape: controlShape,
          foregroundColor: p.accent,
          textStyle: text.titleSmall,
        ).copyWith(overlayColor: pressOverlay),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(36, 36),
          foregroundColor: p.secondaryLabel,
          shape: controlShape,
        ).copyWith(overlayColor: pressOverlay),
      ),
      chipTheme: ChipThemeData(
        shape: StadiumBorder(side: BorderSide(color: p.border)),
        side: BorderSide(color: p.border),
        backgroundColor: p.surface,
        selectedColor: p.accent,
        showCheckmark: false,
        labelStyle: text.bodySmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: WidgetStateColor.resolveWith(
              (s) => s.contains(WidgetState.selected) ? Colors.white : p.label),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        side: BorderSide(color: p.tertiaryLabel, width: 1.5),
        fillColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? p.accent : Colors.transparent),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.accent,
        linearTrackColor: p.fillStrong,
        circularTrackColor: Colors.transparent,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: p.label,
        unselectedLabelColor: p.secondaryLabel,
        labelStyle: text.titleSmall,
        unselectedLabelStyle: text.titleSmall?.copyWith(fontWeight: FontWeight.w500),
        indicatorSize: TabBarIndicatorSize.label,
        indicator: UnderlineTabIndicator(
          borderSide: BorderSide(color: p.accent, width: 2.5),
          borderRadius: BorderRadius.circular(2),
        ),
        dividerColor: p.separator,
        dividerHeight: 1,
        overlayColor: pressOverlay,
        labelPadding: const EdgeInsets.symmetric(horizontal: 12),
        tabAlignment: TabAlignment.start,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.raised,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shadowColor: const Color(0x330f172a),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSheet),
          side: BorderSide(color: p.border),
        ),
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium?.copyWith(color: p.secondaryLabel),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: p.sidebar,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.raised,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shadowColor: const Color(0x330f172a),
        shape: floatingShape,
        textStyle: text.bodyMedium,
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(p.raised),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          elevation: const WidgetStatePropertyAll(8),
          shadowColor: const WidgetStatePropertyAll(Color(0x330f172a)),
          shape: WidgetStatePropertyAll(floatingShape),
          padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(vertical: 6)),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: colors.inverseSurface,
          borderRadius: BorderRadius.circular(radiusSmall),
        ),
        textStyle: text.labelMedium?.copyWith(color: colors.onInverseSurface),
        waitDuration: const Duration(milliseconds: 500),
      ),
      scrollbarTheme: ScrollbarThemeData(
        radius: const Radius.circular(8),
        thickness: const WidgetStatePropertyAll(6),
        thumbColor: WidgetStatePropertyAll(p.secondaryLabel.withValues(alpha: 0.4)),
      ),
    );
  }
}

/// Card surface: 20 radius, hairline border, soft lift (border only in dark).
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding = EdgeInsets.zero});
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: AppPalette.of(context).card(),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppDesign.radiusCard - 1),
          child: Padding(padding: padding, child: child),
        ),
      );
}

/// Fades the edges of a horizontal scroller that has more content that way,
/// so clipped items read as "scroll for more" rather than as stray glyphs.
class AppEdgeFade extends StatefulWidget {
  const AppEdgeFade({super.key, required this.child});
  final Widget child;

  @override
  State<AppEdgeFade> createState() => _AppEdgeFadeState();
}

class _AppEdgeFadeState extends State<AppEdgeFade> {
  static const _fadeWidth = 24.0;

  bool _fadeStart = false;
  bool _fadeEnd = false;

  void _update(ScrollMetrics m) {
    if (m.axis != Axis.horizontal) return;
    final start = m.extentBefore > 0.5;
    final end = m.extentAfter > 0.5;
    if (start != _fadeStart || end != _fadeEnd) {
      setState(() {
        _fadeStart = start;
        _fadeEnd = end;
      });
    }
  }

  bool _onNotification(Notification n) {
    if (n is ScrollMetricsNotification && n.depth == 0) _update(n.metrics);
    if (n is ScrollUpdateNotification && n.depth == 0) _update(n.metrics);
    return false;
  }

  @override
  Widget build(BuildContext context) => NotificationListener<Notification>(
        onNotification: _onNotification,
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) {
            final stop = bounds.width > _fadeWidth * 2 ? _fadeWidth / bounds.width : 0.0;
            return LinearGradient(
              colors: [
                _fadeStart ? Colors.transparent : Colors.black,
                Colors.black,
                Colors.black,
                _fadeEnd ? Colors.transparent : Colors.black,
              ],
              stops: [0, stop, 1 - stop, 1],
            ).createShader(bounds);
          },
          child: widget.child,
        ),
      );
}

/// Uppercase overline above fields and in-card groups.
class AppFieldLabel extends StatelessWidget {
  const AppFieldLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text.toUpperCase(),
        style: Theme.of(context)
            .textTheme
            .labelSmall
            ?.copyWith(color: AppPalette.of(context).secondaryLabel),
      );
}

/// A field with a persistent label 8px above it (never a floating label).
class AppLabeledField extends StatelessWidget {
  const AppLabeledField({super.key, required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [AppFieldLabel(label), const SizedBox(height: 8), child],
      );
}

/// State capsule: tinted background, coloured label.
class AppPill extends StatelessWidget {
  const AppPill({super.key, required this.label, required this.color, this.icon, this.mono = false});
  final String label;
  final Color color;
  final IconData? icon;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final style = mono
        ? AppDesign.mono(context, size: 12, color: color).copyWith(fontWeight: FontWeight.w700)
        : Theme.of(context).textTheme.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w700);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: p.tint(color), borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 4)],
        Text(label, style: style),
      ]),
    );
  }
}

/// iOS-style switch row with title and optional description.
class AppSwitchRow extends StatelessWidget {
  const AppSwitchRow({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final t = Theme.of(context).textTheme;
    return InkWell(
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: t.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: onChanged == null ? p.tertiaryLabel : p.label)),
              if (subtitle != null) Text(subtitle!, style: t.bodySmall),
            ]),
          ),
          const SizedBox(width: 12),
          CupertinoSwitch(
            value: value,
            activeTrackColor: p.accent,
            inactiveTrackColor: p.fillStrong,
            onChanged: onChanged,
          ),
        ]),
      ),
    );
  }
}

/// Centred empty / error state.
class AppStatusView extends StatelessWidget {
  const AppStatusView({super.key, required this.icon, required this.title, this.message, this.color});
  final IconData icon;
  final String title;
  final String? message;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final c = color ?? p.accent;
    final t = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: p.tint(c), shape: BoxShape.circle),
            child: Icon(icon, size: 28, color: c),
          ),
          const SizedBox(height: 14),
          Text(title, style: t.titleMedium, textAlign: TextAlign.center),
          if (message != null) ...[
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Text(message!, style: t.bodySmall, textAlign: TextAlign.center),
            ),
          ],
        ]),
      ),
    );
  }
}

/// Mark + product name.
class AppBrandTitle extends StatelessWidget {
  const AppBrandTitle({super.key, this.markSize = 30});
  final double markSize;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        AppMark(size: markSize),
        const SizedBox(width: 10),
        Text('gcurl', style: Theme.of(context).textTheme.headlineSmall),
      ]);
}

// ---------------------------------------------------------------------------
// Toast: one dark HUD capsule at the bottom, replacing SnackBars.

enum ToastTone { success, error, info }

OverlayEntry? _toastEntry;
Timer? _toastTimer;

void showAppToast(BuildContext context, String message, {ToastTone tone = ToastTone.success}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  _toastTimer?.cancel();
  _toastEntry?.remove();
  final p = AppPalette.of(context);
  final (icon, color) = switch (tone) {
    ToastTone.success => (AppIcons.check, p.success),
    ToastTone.error => (AppIcons.error, p.danger),
    ToastTone.info => (AppIcons.info, p.accent),
  };
  final entry = OverlayEntry(
    builder: (ctx) => Positioned(
      left: 16,
      right: 16,
      bottom: 24 + MediaQuery.viewInsetsOf(ctx).bottom,
      child: IgnorePointer(
        child: Center(
          child: Semantics(
            liveRegion: true,
            child: _ToastBody(icon: icon, color: color, message: message),
          ),
        ),
      ),
    ),
  );
  _toastEntry = entry;
  overlay.insert(entry);
  _toastTimer = Timer(Duration(seconds: tone == ToastTone.error ? 5 : 2), () {
    if (_toastEntry == entry) {
      entry.remove();
      _toastEntry = null;
    }
  });
}

class _ToastBody extends StatelessWidget {
  const _ToastBody({required this.icon, required this.color, required this.message});
  final IconData icon;
  final Color color;
  final String message;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 160),
      builder: (_, v, child) => Opacity(opacity: v, child: child),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: dark ? const Color(0xff2c3544) : const Color(0xe6111827),
          borderRadius: BorderRadius.circular(99),
          boxShadow: const [BoxShadow(color: Color(0x330f172a), blurRadius: 18, offset: Offset(0, 6))],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Flexible(
            child: Text(message,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white)),
          ),
        ]),
      ),
    );
  }
}
