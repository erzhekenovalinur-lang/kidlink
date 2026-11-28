import 'package:flutter/material.dart';

/// Дизайн-система KidLink: «тёплый и спокойный».
/// Цвета совпадают с web/src/app/globals.css. Меняете токен здесь — поменяйте и там.
@immutable
class KidPalette extends ThemeExtension<KidPalette> {
  const KidPalette({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.line,
    required this.fg,
    required this.muted,
    required this.brand,
    required this.brandSoft,
    required this.onBrand,
    required this.accent,
    required this.accentSoft,
    required this.danger,
    required this.dangerSoft,
    required this.warn,
    required this.warnSoft,
    required this.ok,
    required this.okSoft,
  });

  final Color bg, surface, surface2, line, fg, muted;
  final Color brand, brandSoft, onBrand, accent, accentSoft;
  final Color danger, dangerSoft, warn, warnSoft, ok, okSoft;

  static const light = KidPalette(
    bg: Color(0xFFFBF7F2),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFF4EEE6),
    line: Color(0xFFE7DFD4),
    fg: Color(0xFF1E2B2A),
    muted: Color(0xFF5E6B69),
    brand: Color(0xFF1F7A6D),
    brandSoft: Color(0xFFDDF1EC),
    onBrand: Color(0xFFFFFFFF),
    accent: Color(0xFFE0764A),
    accentSoft: Color(0xFFFDE7DC),
    danger: Color(0xFFC23B2B),
    dangerSoft: Color(0xFFFBE3DF),
    warn: Color(0xFFA86F05),
    warnSoft: Color(0xFFFCF0D6),
    ok: Color(0xFF24804D),
    okSoft: Color(0xFFDFF3E7),
  );

  static const dark = KidPalette(
    bg: Color(0xFF0F1716),
    surface: Color(0xFF16211F),
    surface2: Color(0xFF1C2A28),
    line: Color(0xFF263532),
    fg: Color(0xFFE9EFEE),
    muted: Color(0xFF9AAAA7),
    brand: Color(0xFF5CC6B4),
    brandSoft: Color(0xFF183B35),
    onBrand: Color(0xFF06231F),
    accent: Color(0xFFF5A07B),
    accentSoft: Color(0xFF3A2A22),
    danger: Color(0xFFF07A6A),
    dangerSoft: Color(0xFF3A1F1B),
    warn: Color(0xFFE9B44C),
    warnSoft: Color(0xFF382D14),
    ok: Color(0xFF5FCB8E),
    okSoft: Color(0xFF173326),
  );

  @override
  KidPalette copyWith() => this;

  @override
  KidPalette lerp(ThemeExtension<KidPalette>? other, double t) =>
      other is KidPalette && t >= .5 ? other : this;
}

extension KidPaletteX on BuildContext {
  KidPalette get kid => Theme.of(this).extension<KidPalette>() ?? KidPalette.light;
}

ThemeData buildTheme([Brightness brightness = Brightness.light]) {
  final p = brightness == Brightness.dark ? KidPalette.dark : KidPalette.light;
  final scheme = ColorScheme.fromSeed(seedColor: p.brand, brightness: brightness).copyWith(
    primary: p.brand,
    onPrimary: p.onBrand,
    primaryContainer: p.brandSoft,
    onPrimaryContainer: p.fg,
    secondary: p.accent,
    secondaryContainer: p.accentSoft,
    error: p.danger,
    errorContainer: p.dangerSoft,
    surface: p.surface,
    onSurface: p.fg,
    onSurfaceVariant: p.muted,
    outline: p.line,
    outlineVariant: p.line,
    surfaceContainerLowest: p.surface,
    surfaceContainerLow: p.surface,
    surfaceContainer: p.surface,
    surfaceContainerHigh: p.surface2,
    surfaceContainerHighest: p.surface2,
  );
  final pill = RoundedRectangleBorder(borderRadius: BorderRadius.circular(999));
  const label = TextStyle(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: .1);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    extensions: [p],
    scaffoldBackgroundColor: p.bg,
    appBarTheme: AppBarTheme(
      backgroundColor: p.bg,
      foregroundColor: p.fg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: p.fg),
    ),
    cardTheme: CardThemeData(
      color: p.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: p.line),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(88, 56),
        textStyle: label,
        shape: pill,
        backgroundColor: p.brand,
        foregroundColor: p.onBrand,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(88, 56),
        textStyle: label,
        shape: pill,
        foregroundColor: p.brand,
        side: BorderSide(color: p.brand, width: 2),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.brand,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        shape: pill,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.line, width: 2)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.line, width: 2)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.brand, width: 2)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.fg,
      contentTextStyle: TextStyle(color: p.bg, fontSize: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    expansionTileTheme: ExpansionTileThemeData(
      shape: const Border(),
      collapsedShape: const Border(),
      iconColor: p.brand,
      collapsedIconColor: p.muted,
      textColor: p.fg,
      collapsedTextColor: p.fg,
    ),
    dividerTheme: DividerThemeData(color: p.line, thickness: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: p.brand, linearTrackColor: p.surface2),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.onBrand : p.muted),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.brand : p.surface2),
    ),
    listTileTheme: ListTileThemeData(iconColor: p.brand, contentPadding: const EdgeInsets.symmetric(horizontal: 16)),
  );
}
