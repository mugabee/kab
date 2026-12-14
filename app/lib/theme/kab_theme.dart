import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'kab_colors.dart';

/// KAB's light and dark themes (docs/PROJECT_GUIDE.md, "Design").
abstract final class KabTheme {
  static ThemeData light([TargetPlatform? platform]) => _build(_lightScheme, platform);
  static ThemeData dark([TargetPlatform? platform]) => _build(_darkScheme, platform);

  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: KabColors.midnight, // main buttons
    onPrimary: KabColors.gold, // button text on midnight
    primaryContainer: KabColors.midnight,
    onPrimaryContainer: KabColors.gold,
    secondary: KabColors.deepGold, // links and prices on ivory
    onSecondary: KabColors.white,
    secondaryContainer: KabColors.goldTint, // selected chips and segments
    onSecondaryContainer: KabColors.midnight,
    tertiary: KabColors.plum, // women only
    onTertiary: KabColors.white,
    error: KabColors.red,
    onError: KabColors.white,
    surface: KabColors.ivory,
    onSurface: KabColors.midnight,
    onSurfaceVariant: KabColors.warmGrey,
    surfaceContainerLowest: KabColors.white,
    surfaceContainerLow: KabColors.white, // cards
    surfaceContainer: KabColors.white,
    surfaceContainerHigh: KabColors.ivoryDeep, // dialogs, pickers
    surfaceContainerHighest: KabColors.ivoryDeeper,
    outline: KabColors.warmGrey,
    outlineVariant: KabColors.lineLight,
    inverseSurface: KabColors.midnight,
    onInverseSurface: KabColors.ivory,
    inversePrimary: KabColors.gold,
    shadow: Color(0x1A0E1621),
    scrim: Color(0x990E1621),
    surfaceTint: Colors.transparent,
  );

  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: KabColors.gold, // main buttons: gold with midnight text
    onPrimary: KabColors.midnight,
    primaryContainer: KabColors.gold,
    onPrimaryContainer: KabColors.midnight,
    secondary: KabColors.gold, // links and prices on midnight
    onSecondary: KabColors.midnight,
    secondaryContainer: KabColors.nightHighest,
    onSecondaryContainer: KabColors.ivory,
    tertiary: KabColors.plumOnDark,
    onTertiary: KabColors.midnight,
    error: KabColors.redOnDark,
    onError: KabColors.midnight,
    surface: KabColors.midnight,
    onSurface: KabColors.ivory,
    onSurfaceVariant: KabColors.softGrey,
    surfaceContainerLowest: KabColors.nightDeep,
    surfaceContainerLow: KabColors.nightCard, // cards
    surfaceContainer: KabColors.nightCard,
    surfaceContainerHigh: KabColors.nightHigh, // dialogs, pickers
    surfaceContainerHighest: KabColors.nightHighest,
    outline: KabColors.softGrey,
    outlineVariant: KabColors.lineDark,
    inverseSurface: KabColors.ivory,
    onInverseSurface: KabColors.midnight,
    inversePrimary: KabColors.deepGold,
    shadow: Color(0x66000000),
    scrim: Color(0xCC000000),
    surfaceTint: Colors.transparent,
  );

  /// On iPhone the system font (San Francisco) is used; elsewhere the bundled Inter.
  static String? _fontFamily(TargetPlatform platform) =>
      platform == TargetPlatform.iOS || platform == TargetPlatform.macOS ? null : 'Inter';

  /// The only text sizes in the app: 40, 32, 22, 17, 15, 13, 12.
  static TextTheme _textTheme(ColorScheme c) {
    TextStyle s(double size, FontWeight weight, [double spacing = 0, Color? color]) => TextStyle(
          fontSize: size,
          fontWeight: weight,
          letterSpacing: spacing,
          height: 1.25,
          color: color ?? c.onSurface,
        );
    const regular = FontWeight.w400, semi = FontWeight.w600, bold = FontWeight.w700;
    return TextTheme(
      displayLarge: s(40, bold, -1), // big prices
      displayMedium: s(40, bold, -1),
      displaySmall: s(40, bold, -1),
      headlineLarge: s(32, bold, -0.6), // large screen title
      headlineMedium: s(32, bold, -0.6),
      headlineSmall: s(22, semi, -0.3), // title
      titleLarge: s(22, semi, -0.3),
      titleMedium: s(17, semi), // headline
      titleSmall: s(15, semi),
      bodyLarge: s(17, regular),
      bodyMedium: s(15, regular), // body
      bodySmall: s(13, regular, 0, c.onSurfaceVariant), // caption
      labelLarge: s(17, semi), // buttons
      labelMedium: s(13, semi),
      labelSmall: s(12, regular, 0, c.onSurfaceVariant), // small
    );
  }

  static ThemeData _build(ColorScheme c, TargetPlatform? platform) {
    final text = _textTheme(c);
    final light = c.brightness == Brightness.light;
    const buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14)));
    const buttonSize = Size(64, 52);
    OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      colorScheme: c,
      platform: platform,
      fontFamily: _fontFamily(platform ?? defaultTargetPlatform),
      textTheme: text,
      scaffoldBackgroundColor: c.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: c.surface,
        foregroundColor: c.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: text.titleMedium,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: buttonSize, shape: buttonShape, textStyle: text.labelLarge),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: buttonSize,
          shape: buttonShape,
          foregroundColor: c.onSurface,
          side: BorderSide(color: c.outlineVariant),
          textStyle: text.titleSmall,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: c.secondary, textStyle: text.titleSmall),
      ),
      cardTheme: CardThemeData(
        color: c.surfaceContainerLow,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surfaceContainerLow,
        border: border(c.outlineVariant),
        enabledBorder: border(c.outlineVariant),
        focusedBorder: border(c.primary, 1.5),
        errorBorder: border(c.error),
        focusedErrorBorder: border(c.error, 1.5),
        disabledBorder: border(c.outlineVariant.withValues(alpha: 0.5)),
        labelStyle: TextStyle(color: c.onSurfaceVariant),
        hintStyle: TextStyle(color: c.onSurfaceVariant),
      ),
      chipTheme: ChipThemeData(
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
        side: BorderSide(color: c.outlineVariant),
        labelStyle: text.bodyMedium,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          minimumSize: const Size(0, 48),
          side: BorderSide(color: c.outlineVariant),
          textStyle: text.titleSmall,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: light ? KabColors.midnight : KabColors.nightHigh,
        contentTextStyle: text.bodyMedium?.copyWith(color: KabColors.ivory),
        actionTextColor: KabColors.gold,
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surfaceContainerHigh,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
      ),
      dividerTheme: DividerThemeData(color: c.outlineVariant, thickness: 1),
      listTileTheme: ListTileThemeData(iconColor: c.onSurfaceVariant),
    );
  }
}

/// The "KAB" wordmark: Playfair Display, uppercase, widely spaced, in gold.
/// On light screens it uses deep gold, because bright gold is too faint on ivory.
class KabLogo extends StatelessWidget {
  const KabLogo({super.key, this.size = 56});

  final double size;

  @override
  Widget build(BuildContext context) => Text(
        'KAB',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: 'PlayfairDisplay',
          fontVariations: const [FontVariation('wght', 700)],
          fontWeight: FontWeight.w700,
          fontSize: size,
          letterSpacing: 4,
          height: 1,
          color: Theme.of(context).colorScheme.secondary,
        ),
      );
}
