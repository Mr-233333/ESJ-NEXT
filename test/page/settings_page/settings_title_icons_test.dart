import 'package:anx_reader/config/shared_preference_provider.dart';
import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/main.dart' show navigatorKey;
import 'package:anx_reader/page/settings_page/appearance.dart';
import 'package:anx_reader/ui/pages/settings.dart';
import 'package:flutter/cupertino.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:anx_reader/widgets/common/reader_component_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('settings category icons and navigation in English and Arabic',
      (tester) async {
    for (final locale in [const Locale('en'), const Locale('ar')]) {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      SharedPreferences.setMockInitialValues(
          {'developerOptionsEnabled': false});
      await Prefs().initPrefs();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        child: MaterialApp(
          navigatorKey: navigatorKey,
          locale: locale,
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          builder: (context, child) =>
              ReaderComponentTheme(motion: false, child: child!),
          home: const Scaffold(
              body: CustomScrollView(slivers: [SettingsContent()])),
        ),
      ));
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(SettingsContent));
      final l10n = L10n.of(context);
      final categories = <String, IconData>{
        l10n.settingsAppearance: CupertinoIcons.paintbrush,
        l10n.settingsReading: CupertinoIcons.book,
        l10n.settingsSync: CupertinoIcons.arrow_2_circlepath,
        l10n.settingsNarrate: CupertinoIcons.headphones,
        l10n.settingsTranslate: CupertinoIcons.textformat,
        l10n.storage: CupertinoIcons.archivebox,
        l10n.settingsAdvanced: CupertinoIcons.slider_horizontal_3,
        l10n.appAbout: CupertinoIcons.info_circle,
      };
      for (final entry in categories.entries) {
        final tile = find.widgetWithText(GlassListTile, entry.key);
        await tester.scrollUntilVisible(tile, 180,
            scrollable: find.byType(Scrollable).first);
        await tester.pumpAndSettle();
        expect(find.descendant(of: tile, matching: find.byIcon(entry.value)),
            findsOneWidget);
      }
      await tester.drag(
          find.byType(CustomScrollView).first, const Offset(0, 1600));
      await tester.pumpAndSettle();
      final appearance =
          find.widgetWithText(GlassListTile, l10n.settingsAppearance);
      await tester.ensureVisible(appearance);
      await tester.tap(appearance);
      await tester.pumpAndSettle();
      expect(find.byType(AppearanceSetting), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(SettingsContent), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    }
  });
}
