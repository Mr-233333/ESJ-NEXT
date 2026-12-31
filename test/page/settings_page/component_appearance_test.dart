import 'package:anx_reader/config/shared_preference_provider.dart';
import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/page/settings_page/appearance.dart';
import 'package:anx_reader/widgets/common/reader_component_theme.dart';
import 'package:anx_reader/widgets/common/reader_slider.dart';
import 'package:anx_reader/ui/pages/appearance.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:anx_reader_ui/anx_ui.dart' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget host(Prefs prefs,
        {bool reduceMotion = false,
        bool displayControls = false,
        double textScale = 1,
        Locale locale = const Locale('en')}) =>
    ListenableBuilder(
      listenable: prefs,
      builder: (_, __) => MaterialApp(
        locale: locale,
        localizationsDelegates: L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
              disableAnimations: reduceMotion,
              textScaler: TextScaler.linear(textScale)),
          child: ReaderComponentTheme(
            ink: prefs.eInkMode,
            highMaterial: false,
            motion: prefs.componentMotion,
            radius: prefs.componentRadius,
            iconStrokeWidth: prefs.componentIconStrokeWidth,
            child: child!,
          ),
        ),
        home: displayControls
            ? const EsjAppearancePage()
            : const Scaffold(body: AppearanceSetting()),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await L10n.delegate.load(const Locale('en'));
    await L10n.delegate.load(const Locale('fa'));
  });
  testWidgets('icon stroke updates on drag and persists without a reset button',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'locale': 'en', 'themeMode': 'dark'});
    final prefs = Prefs();
    await prefs.initPrefs();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(host(prefs));
    await tester.pumpAndSettle();

    final slider = find.byKey(const ValueKey('component-icon-stroke-slider'));
    final preview = find.byKey(const ValueKey('component-icon-stroke-preview'));
    final reset = find.byKey(const ValueKey('component-icon-stroke-reset'));

    await tester.ensureVisible(slider);
    await tester.pumpAndSettle();
    expect(prefs.componentIconStrokeWidth, ui.AnxIconStrokeTheme.defaultWidth);
    expect(
      ui.AnxIconStrokeTheme.of(tester.element(preview)),
      ui.AnxIconStrokeTheme.defaultWidth,
    );
    final rect = tester.getRect(slider);
    final drag = await tester.startGesture(rect.center);
    await drag.moveTo(rect.centerRight - const Offset(16, 0));
    await tester.pump();
    expect(prefs.componentIconStrokeWidth, ui.AnxIconStrokeTheme.maxWidth);
    expect(
      ui.AnxIconStrokeTheme.of(tester.element(preview)),
      ui.AnxIconStrokeTheme.maxWidth,
    );
    await drag.up();
    await tester.pumpAndSettle();
    expect(tester.widget<ReaderSlider>(slider).value,
        ui.AnxIconStrokeTheme.maxWidth);
    expect(prefs.prefs.getDouble('componentIconStrokeWidth'),
        ui.AnxIconStrokeTheme.maxWidth);

    await prefs.prefs.reload();
    await prefs.initPrefs();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(host(prefs));
    await tester.pumpAndSettle();
    await tester.ensureVisible(slider);
    expect(tester.widget<ReaderSlider>(slider).value,
        ui.AnxIconStrokeTheme.maxWidth);
    expect(reset, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('icon stroke setting remains accessible in narrow RTL layout',
      (tester) async {
    SharedPreferences.setMockInitialValues({'locale': 'fa'});
    final prefs = Prefs();
    await prefs.initPrefs();
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(host(prefs,
        locale: const Locale('fa'), textScale: 1.6, reduceMotion: true));
    await tester.pumpAndSettle();
    final slider = find.byKey(const ValueKey('component-icon-stroke-slider'));
    final reset = find.byKey(const ValueKey('component-icon-stroke-reset'));
    await tester.scrollUntilVisible(slider, 150);
    await tester.pumpAndSettle();
    expect(Directionality.of(tester.element(slider)), TextDirection.rtl);
    // In RTL the maximum is physically on the left.
    final rect = tester.getRect(slider);
    await tester.tapAt(rect.centerLeft + const Offset(16, 0));
    await tester.pumpAndSettle();
    expect(prefs.componentIconStrokeWidth, ui.AnxIconStrokeTheme.maxWidth);
    expect(reset, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('appearance commits a radius drag and persists across reload',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'locale': 'en', 'themeMode': 'dark'});
    final prefs = Prefs();
    await prefs.initPrefs();
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(host(prefs));
    await tester.pumpAndSettle();

    final radius = find.byKey(const ValueKey('component-radius-slider'));
    await tester.ensureVisible(radius);
    expect(prefs.prefs.containsKey('componentRadius'), isFalse);
    expect(tester.widget<ReaderSlider>(radius).value, 32);
    expect(ui.AnxTheme.of(tester.element(radius)).cornerRadius, 32);
    final rect = tester.getRect(radius);
    final drag = await tester.startGesture(rect.center);
    await drag.moveTo(rect.centerLeft + const Offset(18, 0));
    await tester.pump();
    // Drag previews locally; it must not write global preferences yet.
    expect(prefs.componentRadius, ui.AnxTheme.defaultCornerRadius);
    await drag.up();
    await tester.pumpAndSettle();
    expect(prefs.componentRadius, 0);
    expect(tester.widget<ReaderSlider>(radius).value, 0);
    expect(ui.AnxTheme.of(tester.element(radius)).cornerRadius, 0);
    expect(prefs.prefs.getDouble('componentRadius'), 0);

    // Reload the actual preferences and recreate the route.
    await prefs.prefs.reload();
    await prefs.initPrefs();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(host(prefs));
    await tester.pumpAndSettle();
    await tester.ensureVisible(radius);
    expect(tester.widget<ReaderSlider>(radius).value, 0);
    expect(ui.AnxTheme.of(tester.element(radius)).cornerRadius, 0);
  });

  testWidgets('explicit old radius survives reload without a reset button',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'locale': 'en', 'componentRadius': 20.0});
    final prefs = Prefs();
    await prefs.initPrefs();
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(host(prefs, textScale: 1.6));
    await tester.pumpAndSettle();
    final radius = find.byKey(const ValueKey('component-radius-slider'));
    final reset = find.byKey(const ValueKey('component-radius-reset'));
    await tester.scrollUntilVisible(radius, 140);
    await tester.pumpAndSettle();
    expect(prefs.componentRadius, 20);
    expect(tester.widget<ReaderSlider>(radius).value, 20);
    expect(ui.AnxTheme.of(tester.element(radius)).cornerRadius, 20);

    expect(reset, findsNothing);
    await prefs.prefs.reload();
    await prefs.initPrefs();
    expect(prefs.componentRadius, 20);
    prefs.componentRadius = -5;
    expect(prefs.componentRadius, 0);
    prefs.componentRadius = 55;
    expect(prefs.componentRadius, 32);
    expect(tester.takeException(), isNull);
  });

  test('appearance labels omit brand terms across supported locales', () async {
    for (final locale in L10n.supportedLocales) {
      final strings = await L10n.delegate.load(locale);
      for (final value in [
        strings.componentHighMaterial,
        strings.componentHighMaterialDescription
      ]) {
        expect(value, isNotEmpty, reason: locale.toLanguageTag());
        expect(
            value,
            isNot(contains(
                RegExp(r'Liquid Glass|Soft Glass', caseSensitive: false))),
            reason: locale.toLanguageTag());
      }
    }
  });

  testWidgets('E-ink and system reduced motion preserve the saved choices',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'locale': 'en', 'themeMode': 'dark', 'componentHighMaterial': true});
    final prefs = Prefs();
    await prefs.initPrefs();
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(host(prefs, displayControls: true));
    await tester.pumpAndSettle();

    Finder control(String name) => find.descendant(
        of: find.byKey(ValueKey(name)), matching: find.byType(GlassSwitch));
    Future<void> toggle(String name) async {
      final finder = control(name);
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    ui.AnxTheme theme() =>
        ui.AnxTheme.of(tester.element(control('component-motion')));

    expect(theme().display, ui.Display.soft);
    expect(prefs.glassMaterial, GlassMaterial.standard);
    expect(theme().motion, isTrue);

    await toggle('component-motion');
    expect(theme().motion, isFalse);
    expect(prefs.openBookAnimation, isFalse);
    await toggle('component-eink');
    expect(theme().display, ui.Display.ink);
    expect(tester.widget<GlassSwitch>(control('component-motion')).onChanged,
        isNull);
    expect(prefs.themeMode, ThemeMode.dark);
    await toggle('component-eink');
    expect(theme().display, ui.Display.soft);
    expect(theme().motion, isFalse);
    await toggle('component-motion');
    expect(theme().motion, isTrue);

    await tester
        .pumpWidget(host(prefs, displayControls: true, reduceMotion: true));
    await tester.pumpAndSettle();
    expect(theme().motion, isFalse);
    expect(tester.widget<GlassSwitch>(control('component-motion')).onChanged,
        isNull);
    expect(prefs.componentMotion, isTrue);
    expect(prefs.componentHighMaterial, isTrue);
  });
}
