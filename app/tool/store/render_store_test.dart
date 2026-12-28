// Draws the pictures for the Google Play page from real screenshots (tool/store/screens/,
// taken on the local test server with made-up people). Not part of the normal tests:
//   flutter test tool/store/render_store_test.dart
// Saves them in ../store/google-play/ as JPEG-ready PNG files.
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
  await tester.pumpWidget(Directionality(
    textDirection: TextDirection.ltr,
    child: RepaintBoundary(key: key, child: SizedBox.fromSize(size: size, child: child)),
  ));
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final bytes = await (await boundary.toImage()).toByteData(format: ui.ImageByteFormat.png);
    File('../store/google-play/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

/// The part of a screenshot between [top] and [bottom] (pixels of the original).
class _Crop extends CustomPainter {
  _Crop(this.image, this.top, this.bottom);

  final ui.Image image;
  final double top;
  final double bottom;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawImageRect(
        image,
        Rect.fromLTRB(0, top, image.width.toDouble(), bottom),
        Offset.zero & size,
        Paint()..filterQuality = FilterQuality.high,
      );

  @override
  bool shouldRepaint(_Crop old) => false;
}

const _inter = TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w700, letterSpacing: -1, height: 1.2);

void main() {
  setUpAll(() async {
    await (FontLoader('Playfair Display')..addFont(rootBundle.load('assets/fonts/PlayfairDisplay.ttf'))).load();
    await (FontLoader('Inter')..addFont(rootBundle.load('assets/fonts/Inter-Bold.ttf'))).load();
  });

  testWidgets('render store pictures', (tester) async {
    addTearDown(tester.view.reset);
    // name, caption, first and last line of the screenshot to show (the status bar is left out).
    const shots = [
      ('1-find', 'results', 'Find a car already going your way', 80.0, 2330.0),
      ('2-cost', 'detail', 'Know your travel cost before you join', 80.0, 2330.0),
      ('3-pin', 'trips', 'Board with your own PIN', 80.0, 1480.0),
      ('4-chat', 'chat', 'Agree on the pickup in the group chat', 1480.0, 2330.0),
    ];
    for (final (name, file, caption, top, bottom) in shots) {
      final image = (await tester.runAsync(() async {
        final codec = await ui.instantiateImageCodec(File('tool/store/screens/$file.png').readAsBytesSync());
        return (await codec.getNextFrame()).image;
      }))!;
      // As wide as fits: 920 px, or less for a tall screenshot.
      final ratio = image.width / (bottom - top);
      final width = (1400 * ratio).clamp(0, 920).toDouble();
      await _render(
        tester,
        name,
        const Size(1080, 1920),
        ColoredBox(
          color: KabColors.midnight,
          child: Column(children: [
            SizedBox(
              height: 400,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 80),
                  child: Text(caption,
                      textAlign: TextAlign.center, style: _inter.copyWith(fontSize: 72, color: KabColors.ivory)),
                ),
              ),
            ),
            SizedBox(
              height: 1420,
              child: Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(40),
                  child: CustomPaint(size: Size(width, width / ratio), painter: _Crop(image, top, bottom)),
                ),
              ),
            ),
          ]),
        ),
      );
    }

    await _render(
      tester,
      'feature',
      const Size(1024, 500),
      ColoredBox(
        color: KabColors.midnight,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Text('KAB',
              style: TextStyle(
                  fontFamily: 'Playfair Display',
                  fontSize: 170,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 14,
                  height: 1,
                  color: KabColors.gold)),
          const SizedBox(height: 32),
          Text('Share the trip. Share the cost.',
              style: _inter.copyWith(fontSize: 40, letterSpacing: -0.5, color: KabColors.ivory)),
        ]),
      ),
    );
  });
}
