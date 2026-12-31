import 'package:anx_reader_ui/anx_ui.dart';
import 'package:anx_reader_ui/l10n/generated/strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Finder action(String label) =>
    find.byWidgetPredicate((w) => w is AnxPress && w.label == label);

Widget scope(Widget child, {bool motion = true, Display mode = Display.soft}) =>
    MaterialApp(
      localizationsDelegates: Strings.localizationsDelegates,
      supportedLocales: Strings.supportedLocales,
      home: AnxTheme(
        display: mode,
        motion: motion,
        child: Center(child: child),
      ),
    );

void main() {
  testWidgets('number carry can be interrupted, reversed and stopped', (
    t,
  ) async {
    Widget counter(int n, {bool motion = true}) => scope(
      AnxNumber(n, style: const TextStyle(fontSize: 24)),
      motion: motion,
    );
    await t.pumpWidget(counter(99));
    expect(find.text('99'), findsOneWidget);
    await t.pumpWidget(counter(100));
    await t.pump(const Duration(milliseconds: 93));
    final wheels = find.descendant(
      of: find.byType(AnxNumber),
      matching: find.byType(FractionalTranslation),
    );
    expect(wheels, findsNWidgets(6));
    await t.pumpWidget(counter(98));
    await t.pump(const Duration(milliseconds: 35));
    await t.pumpWidget(counter(105));
    await t.pumpAndSettle();
    expect(find.text('105'), findsOneWidget);
    await t.pumpWidget(counter(9));
    await t.pump(const Duration(milliseconds: 53));
    await t.pumpWidget(counter(9, motion: false));
    expect(wheels, findsNothing);
    expect(find.text('9'), findsOneWidget);
    expect(t.binding.transientCallbackCount, 0);
  });

  testWidgets('switch drag follows the thumb and commits only at release', (
    t,
  ) async {
    final changes = <bool>[];
    await t.pumpWidget(
      scope(
        AnxSwitch(
          label: 'test',
          compact: true,
          value: false,
          onChanged: changes.add,
        ),
      ),
    );
    final track = action('test');
    final thumb = find.descendant(
      of: track,
      matching: find.byWidgetPredicate(
        (w) => w is SizedBox && w.height == 24.4,
      ),
    );
    final before = t.getCenter(thumb);
    final finger = await t.startGesture(before);
    await finger.moveBy(const Offset(20, 0));
    await t.pump();
    expect(t.getCenter(thumb).dx, greaterThan(before.dx + 9));
    expect(changes, isEmpty);
    await finger.up();
    await t.pumpAndSettle();
    expect(changes, [true]);
  });
}
