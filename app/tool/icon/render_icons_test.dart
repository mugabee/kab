// Draws KAB's app icon and launch logo with Flutter, using the bundled Playfair
// Display font, and saves them as PNG files in tool/icon/out/. Not part of the
// normal tests; run it on its own when the icon changes:
//   flutter test tool/icon/render_icons_test.dart
// then tool/icon/install_icons.sh copies every size into android/ and ios/.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/theme/kab_colors.dart';

Future<void> _render(WidgetTester tester, String name, Size size, Widget child) async {
  final key = GlobalKey();
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(key: key, child: SizedBox.fromSize(size: size, child: child)),
    ),
  );
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('tool/icon/out/$name.png')..createSync(recursive: true);
    file.writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

Widget _wordmark(double fontSize) => Text(
      'KAB',
      textAlign: TextAlign.center,
      style: TextStyle(
        fontFamily: 'Playfair Display',
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        letterSpacing: fontSize * 0.08,
        height: 1,
        color: KabColors.gold,
      ),
    );

void main() {
  setUpAll(() async {
    final font = FontLoader('Playfair Display')..addFont(rootBundle.load('assets/fonts/PlayfairDisplay.ttf'));
    await font.load();
  });

  testWidgets('render icons', (tester) async {
    // iPhone and the stores: a full square (the system rounds the corners).
    await _render(tester, 'icon_full', const Size(1024, 1024),
        ColoredBox(color: KabColors.midnight, child: Center(child: _wordmark(330))));
    // Android adaptive icon foreground: only the middle of the square is safe to show.
    await _render(tester, 'icon_foreground', const Size(1024, 1024), Center(child: _wordmark(230)));
    // Launch screen logo, on midnight.
    await _render(tester, 'launch_logo', const Size(600, 240), Center(child: _wordmark(150)));
    addTearDown(tester.view.reset);
  });
}
