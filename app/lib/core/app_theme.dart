import 'package:flutter/material.dart';

/// The ParkAhead palette. Cream is the page, light blue the soft surface, blue marks what
/// is selected, peach is for small highlights, and the deep navy carries text, icons,
/// main buttons and the bottom bar.
class AppColors {
  static const peach = Color(0xFFF4BAA3);
  static const cream = Color(0xFFF4F0E2);
  static const sky = Color(0xFFA6C8E2);
  static const blue = Color(0xFF619DC6);
  static const action = Color(0xFF66A9DC); // the floating action button: same hue as blue, a little brighter
  static const ink = Color(
    0xFF1E3A52,
  ); // added: deep navy, readable on every palette colour
  static const card = Color(
    0xFFFBF9F3,
  ); // a touch lighter than the page, for cards
  static const muted = Color(0xFF4A6275); // secondary text on cream
  static const warn = Color(
    0xFF7A2E00,
  ); // "ending soon": dark orange-brown, readable on light blue
}

const double kCardRadius = 24;

/// The page and surface colours. Everything else (navy, blue, peach, sky) is shared.
/// Drivers get the cool grey-teal background; officers keep the warm cream.
class AppPalette {
  final Color background; // behind everything
  final Color
  card; // cards, inputs, sheets: a touch lighter than the background
  final Color high; // slightly darker soft surfaces
  final Color highest; // inactive switch tracks and similar
  final Color line; // dividers and borders

  const AppPalette({
    required this.background,
    required this.card,
    required this.high,
    required this.highest,
    required this.line,
  });

  static const warm = AppPalette(
    background: AppColors.cream,
    card: AppColors.card,
    high: Color(0xFFEFEADB),
    highest: Color(0xFFE9E4D4),
    line: Color(0xFFD8D3C3),
  );

  static const cool = AppPalette(
    background: Color(0xFFE8EFEF),
    card: Color(0xFFF7FAFA),
    high: Color(0xFFDCE7E7),
    highest: Color(0xFFD3E0E0),
    line: Color(0xFFC6D5D5),
  );
}

ThemeData buildAppTheme({AppPalette palette = AppPalette.warm}) {
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.blue).copyWith(
    primary: AppColors.ink,
    onPrimary: AppColors.cream,
    primaryContainer: AppColors.sky,
    onPrimaryContainer: AppColors.ink,
    secondary: AppColors.blue,
    onSecondary: AppColors.ink,
    secondaryContainer: const Color(0xFFCFE2F0),
    onSecondaryContainer: AppColors.ink,
    tertiary: AppColors.peach,
    onTertiary: AppColors.ink,
    tertiaryContainer: AppColors.peach,
    onTertiaryContainer: AppColors.ink,
    surface: palette.background,
    onSurface: AppColors.ink,
    onSurfaceVariant: AppColors.muted,
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: palette.card,
    surfaceContainer: palette.card,
    surfaceContainerHigh: palette.high,
    surfaceContainerHighest: palette.highest,
    surfaceTint: Colors.transparent,
    outline: const Color(0xFF8DA2B3),
    outlineVariant: palette.line,
    error: const Color(0xFFB3382C),
    onError: Colors.white,
    errorContainer: const Color(0xFFF9DAD5),
    onErrorContainer: const Color(0xFF5C1A12),
    inverseSurface: AppColors.ink,
    onInverseSurface: AppColors.cream,
  );

  final text = Typography.material2021().black.apply(
    fontFamily: 'Outfit',
    bodyColor: AppColors.ink,
    displayColor: AppColors.ink,
  );

  const stadium = StadiumBorder();
  final inputBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide(color: scheme.outline),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Outfit',
    textTheme: text,
    scaffoldBackgroundColor: palette.background,
    canvasColor: palette.background,
    appBarTheme: AppBarTheme(
      backgroundColor: palette.background,
      foregroundColor: AppColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge?.copyWith(
        fontWeight: FontWeight.w600,
        fontSize: 22,
      ),
    ),
    cardTheme: CardThemeData(
      color: palette.card,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kCardRadius),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: stadium,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        textStyle: const TextStyle(
          fontFamily: 'Outfit',
          fontWeight: FontWeight.w600,
          fontSize: 15,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: stadium,
        side: const BorderSide(color: AppColors.ink, width: 1.4),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        textStyle: const TextStyle(
          fontFamily: 'Outfit',
          fontWeight: FontWeight.w600,
          fontSize: 15,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: stadium,
        textStyle: const TextStyle(
          fontFamily: 'Outfit',
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(shape: const CircleBorder()),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.action,
      foregroundColor: AppColors.ink,
      elevation: 3,
      shape: StadiumBorder(),
      extendedTextStyle: TextStyle(
        fontFamily: 'Outfit',
        fontWeight: FontWeight.w600,
        fontSize: 15,
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: palette.card,
      selectedColor: AppColors.blue,
      disabledColor: palette.card,
      side: BorderSide(color: palette.line),
      shape: stadium,
      labelStyle: const TextStyle(
        fontFamily: 'Outfit',
        fontWeight: FontWeight.w500,
        color: AppColors.ink,
      ),
      secondaryLabelStyle: const TextStyle(
        fontFamily: 'Outfit',
        fontWeight: FontWeight.w600,
        color: AppColors.ink,
      ),
      checkmarkColor: AppColors.ink,
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        shape: WidgetStatePropertyAll(stadium),
        side: WidgetStatePropertyAll(BorderSide(color: palette.line)),
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) =>
              s.contains(WidgetState.selected) ? AppColors.blue : palette.card,
        ),
        foregroundColor: const WidgetStatePropertyAll(AppColors.ink),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.w600),
        ),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? Colors.white
            : const Color(0xFF8DA2B3),
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) =>
            s.contains(WidgetState.selected) ? AppColors.blue : palette.highest,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? Colors.transparent
            : const Color(0xFF8DA2B3),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.card,
      border: inputBorder,
      enabledBorder: inputBorder,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.ink, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: scheme.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: scheme.error, width: 2),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: palette.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.ink,
      contentTextStyle: const TextStyle(
        fontFamily: 'Outfit',
        color: AppColors.cream,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: palette.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    dividerTheme: DividerThemeData(color: palette.line, thickness: 1, space: 1),
    badgeTheme: const BadgeThemeData(
      backgroundColor: AppColors.peach,
      textColor: AppColors.ink,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: AppColors.ink,
      linearTrackColor: AppColors.ink.withValues(alpha: 0.12),
      linearMinHeight: 6,
    ),
    listTileTheme: const ListTileThemeData(iconColor: AppColors.ink),
  );
}
