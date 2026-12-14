import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/theme/kab_colors.dart';
import 'package:kab/theme/kab_theme.dart';
import 'package:kab/theme/map_style.dart';

/// WCAG contrast ratio between two colours (1 to 21).
double contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  test('the light theme uses the KAB palette', () {
    final c = KabTheme.light().colorScheme;
    expect(c.primary, KabColors.midnight, reason: 'main buttons are midnight');
    expect(c.onPrimary, KabColors.gold, reason: 'with gold text');
    expect(c.surface, KabColors.ivory);
    expect(c.surfaceContainerLow, KabColors.white, reason: 'cards are white on ivory');
    expect(c.secondary, KabColors.deepGold, reason: 'prices and links on ivory');
    expect(c.error, KabColors.red);
    expect(c.tertiary, KabColors.plum, reason: 'women only');
  });

  test('the dark theme uses the KAB palette', () {
    final c = KabTheme.dark().colorScheme;
    expect(c.surface, KabColors.midnight);
    expect(c.primary, KabColors.gold, reason: 'main buttons are gold');
    expect(c.onPrimary, KabColors.midnight, reason: 'text on gold is always midnight');
    expect(c.surfaceContainerLow, KabColors.nightCard);
    expect(c.onSurfaceVariant, KabColors.softGrey);
  });

  for (final (name, theme) in [('light', KabTheme.light()), ('dark', KabTheme.dark())]) {
    test('every text colour in the $name theme is readable (WCAG AA, 4.5:1)', () {
      final c = theme.colorScheme;
      final pairs = {
        'text on the screen': (c.onSurface, c.surface),
        'text on cards': (c.onSurface, c.surfaceContainerLow),
        'grey text on the screen': (c.onSurfaceVariant, c.surface),
        'grey text on cards': (c.onSurfaceVariant, c.surfaceContainerLow),
        'prices and links on the screen': (c.secondary, c.surface),
        'prices and links on cards': (c.secondary, c.surfaceContainerLow),
        'main button text': (c.onPrimary, c.primary),
        'errors on the screen': (c.error, c.surface),
        'errors on cards': (c.error, c.surfaceContainerLow),
        'women-only label': (c.tertiary, c.surface),
        'selected chips': (c.onSecondaryContainer, c.secondaryContainer),
        'text in dialogs': (c.onSurface, c.surfaceContainerHigh),
        'messages at the bottom': (theme.snackBarTheme.contentTextStyle!.color!, theme.snackBarTheme.backgroundColor!),
      };
      pairs.forEach((what, pair) {
        expect(contrast(pair.$1, pair.$2), greaterThanOrEqualTo(4.5), reason: what);
      });
    });
  }

  test('Android uses Inter; iPhone uses its own system font', () {
    expect(KabTheme.light(TargetPlatform.android).textTheme.bodyMedium!.fontFamily, 'Inter');
    expect(KabTheme.light(TargetPlatform.iOS).textTheme.bodyMedium!.fontFamily, 'CupertinoSystemText',
        reason: "Flutter's name for Apple's San Francisco font");
  });

  test('only the type scale sizes are used', () {
    final t = KabTheme.light().textTheme;
    final styles = [
      t.displayLarge, t.displayMedium, t.displaySmall, t.headlineLarge, t.headlineMedium, t.headlineSmall,
      t.titleLarge, t.titleMedium, t.titleSmall, t.bodyLarge, t.bodyMedium, t.bodySmall,
      t.labelLarge, t.labelMedium, t.labelSmall,
    ];
    for (final style in styles) {
      expect([40.0, 32.0, 22.0, 17.0, 15.0, 13.0, 12.0], contains(style!.fontSize));
    }
  });

  test('the map is midnight in the dark theme and normal in the light theme', () {
    expect(kabMapStyle(Brightness.light), isNull);
    final rules = (jsonDecode(kabMapStyle(Brightness.dark)!) as List).cast<Map<String, dynamic>>();
    final land = rules.firstWhere((r) => r['featureType'] == null && r['elementType'] == 'geometry');
    expect(land['stylers'], [
      {'color': '#0e1621'}, // midnight
    ]);
    final roads = rules.firstWhere((r) => r['featureType'] == 'road' && r['elementType'] == 'geometry');
    expect(roads['stylers'], [
      {'color': '#1a2330'}, // night card
    ]);
  });
}
