// The shared screen layout: one large title, and one main button that stays at
// the bottom, within thumb reach, even on long forms and with the keyboard open.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kab/theme/kab_screen.dart';
import 'package:kab/theme/kab_theme.dart';

void main() {
  /// A small Android phone: 360 x 740 points.
  void smallPhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(720, 1480);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
  }

  Widget longForm({VoidCallback? onPressed}) => MaterialApp(
        theme: KabTheme.light(),
        home: KabScreen(
          label: 'Step 1',
          title: 'A long form',
          mainButton: FilledButton(key: const Key('main'), onPressed: onPressed ?? () {}, child: const Text('Go')),
          children: [for (var i = 0; i < 40; i++) TextField(key: Key('field-$i'))],
        ),
      );

  testWidgets('shows the label and the large title', (tester) async {
    await tester.pumpWidget(longForm());
    expect(find.text('Step 1'), findsOneWidget);
    final title = tester.widget<Text>(find.text('A long form'));
    expect(title.style?.fontSize, 32);
  });

  testWidgets('the main button is on screen without scrolling, and can be tapped', (tester) async {
    smallPhone(tester);
    var tapped = 0;
    await tester.pumpWidget(longForm(onPressed: () => tapped++));
    expect(find.byKey(const Key('field-39')), findsNothing, reason: 'the end of the form is far below');

    final button = tester.getRect(find.byKey(const Key('main')));
    expect(button.bottom, lessThanOrEqualTo(740));
    expect(button.width, greaterThan(300), reason: 'full width');
    await tester.tap(find.byKey(const Key('main')));
    expect(tapped, 1);
  });

  testWidgets('the main button stays put while the form scrolls', (tester) async {
    smallPhone(tester);
    await tester.pumpWidget(longForm());
    final before = tester.getRect(find.byKey(const Key('main')));
    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(const Key('main'))), before);
  });

  testWidgets('the main button sits just above the keyboard', (tester) async {
    smallPhone(tester);
    await tester.pumpWidget(longForm());
    tester.view.viewInsets = const FakeViewPadding(bottom: 300 * 2); // a 300-point keyboard
    addTearDown(tester.view.resetViewInsets);
    await tester.pump();
    final button = tester.getRect(find.byKey(const Key('main')));
    expect(button.bottom, lessThanOrEqualTo(740 - 300));
  });
}
