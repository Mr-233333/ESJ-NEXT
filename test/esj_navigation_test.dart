import 'package:anx_reader/page/home_page/ai_page.dart';
import 'package:anx_reader/page/home_page/notes_page.dart';
import 'package:anx_reader/providers/notes_statistics.dart';
import 'package:anx_reader/config/shared_preference_provider.dart';
import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/main.dart';
import 'package:anx_reader/models/book.dart';
import 'package:anx_reader/models/tag.dart';
import 'package:anx_reader/page/home_page.dart';
import 'package:anx_reader/page/home_page/catalog_page.dart';
import 'package:anx_reader/page/home_page/start_page.dart';
import 'package:anx_reader/page/home_page/settings_page.dart';
import 'package:anx_reader/page/settings_page/more_settings_page.dart';
import 'package:anx_reader/providers/book_list.dart';
import 'package:anx_reader/providers/tags.dart';
import 'package:anx_reader/widgets/bookshelf/sync_button.dart';
import 'package:anx_reader/widgets/common/reader_component_theme.dart';
import 'package:anx_reader/widgets/settings/theme_mode.dart';
import 'package:anx_reader/widgets/settings/about.dart';
import 'package:anx_reader_ui/widgets/liquid.dart';
import 'package:anx_reader_ui/widgets/tab_lens.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_floating_bottom_bar/flutter_floating_bottom_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart' as provider;
import 'package:shared_preferences/shared_preferences.dart';

class EmptyLibrary extends BookList {
  @override
  Future<List<List<Book>>> build() async => [];
}

class EmptyTags extends TagList {
  @override
  Future<List<Tag>> build() async => [];
}

class EmptyNoteCounts extends NotesStatistics {
  @override
  Future<Map<String, int>> build() async =>
      {'numberOfNotes': 0, 'numberOfBooks': 0};
}

class EmptyNotes extends BookIdAndNotes {
  @override
  Future<List<Map<String, dynamic>>> build() async => [];
}

Widget host(
    {Brightness brightness = Brightness.light,
    bool liquid = false,
    List<Book> recent = const []}) {
  return ProviderScope(
    overrides: [
      notesStatisticsProvider.overrideWith(EmptyNoteCounts.new),
      bookIdAndNotesProvider.overrideWith(EmptyNotes.new),
      recentBooksProvider.overrideWith((ref) async => recent),
      bookListProvider.overrideWith(EmptyLibrary.new),
      tagListProvider.overrideWith(EmptyTags.new),
    ],
    child: provider.ChangeNotifierProvider.value(
      value: Prefs(),
      child: MaterialApp(
        navigatorKey: navigatorKey,
        locale: const Locale('zh', 'CN'),
        localizationsDelegates: L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        theme: ThemeData(
            colorSchemeSeed: Prefs().themeColor, brightness: brightness),
        builder: (_, child) => ReaderComponentTheme(
            highMaterial: liquid, seed: Prefs().themeColor, child: child!),
        home: const HomeNavigation(),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({'reduceVibrationFeedback': true});
    await Prefs().initPrefs();
  });

  test('catalog matches only titles and authors, ignoring case and whitespace',
      () {
    expect(searchDemoBooks('  mIRA lIn '), [demoBooks[2]]);
    expect(searchDemoBooks('邮局'), [demoBooks.first]);
    expect(searchDemoBooks('明天'), isEmpty);
    expect(searchDemoBooks('  '), isEmpty);
  });

  testWidgets('Recent books show saved progress and handle long titles',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(host(recent: [
      Book.mock().copyWith(title: '灯塔日志' * 12, readingPercentage: .375),
      Book.mock().copyWith(id: 2, title: '远行', readingPercentage: .8),
    ]));
    await tester.pumpAndSettle();
    expect(find.text('38%'), findsOneWidget);
    expect(find.text('最近阅读'), findsOneWidget);
    expect(find.text('80%'), findsOneWidget);
    expect(find.text('前往书库'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  // Sync is a singleton tied to the root ProviderScope. Resize that same app.
  testWidgets('Home, shelf, catalog, search and back on phone and tablet',
      (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final size in [const Size(320, 610), const Size(900, 440)]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(host(
          brightness: size.width > 600 ? Brightness.dark : Brightness.light));
      await tester.pumpAndSettle();
      Future<void> tap(Finder target) async {
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      Future<void> back() async {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }

      expect(find.text('统计'), findsOneWidget);
      expect(find.text('笔记'), findsOneWidget);
      expect(find.text('AI'), findsOneWidget);
      await tap(find.text('笔记'));
      expect(find.byType(NotesPage), findsOneWidget);
      await back();
      await tap(find.text('AI'));
      expect(find.byType(AiPage), findsOneWidget);
      await back();
      await tap(find.text('前往书库'));
      expect(find.byType(SyncButton), findsOneWidget);
      expect(find.text('导入电子书'), findsOneWidget);
      await tap(find.byKey(const ValueKey('tab-store')));
      expect(find.text('演示数据 · 暂未连接 ESJ'), findsOneWidget);
      await tap(find.text('潮汐邮局').last);
      expect(find.text(demoBooks.first.description), findsOneWidget);
      await back();
      await tap(find.byKey(const ValueKey('tab-search')));
      await tester.enterText(find.byType(TextField), 'xyz');
      await tester.pumpAndSettle();
      expect(find.textContaining('没有找到匹配'), findsOneWidget);
      if (size.width < 600) {
        tester.view.viewInsets = const FakeViewPadding(bottom: 240);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('tab-home')), findsNothing);
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('tab-home')), findsOneWidget);
      }
      await tester.enterText(find.byType(TextField), 'mira');
      await tester.pumpAndSettle();
      expect(find.text('Mira Lin'), findsOneWidget);
      expect(find.text('唐小满'), findsNothing);
      await tap(find.text('Mira Lin'));
      expect(find.text(demoBooks[2].description), findsWidgets);
      await back();
      await back();
      expect(find.byType(StartPage), findsOneWidget);
      await tap(find.byTooltip('设置'));
      expect(find.byType(SettingsPage), findsOneWidget);
      expect(find.byType(ChangeThemeMode), findsOneWidget);
      expect(find.byType(About), findsOneWidget);
      expect(find.textContaining('WebDAV'), findsWidgets);
      expect(find.text('更多设置'), findsOneWidget);
      expect(find.text('ESJ NEXT'), findsOneWidget);
      await tap(find.text('更多设置'));
      expect(find.byType(SubMoreSettings), findsOneWidget);
      await back();
      await back();
      expect(find.byType(StartPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Continuous tab motion and one system click per selection',
      (t) async {
    await t.binding.setSurfaceSize(const Size(390, 740));
    addTearDown(() => t.binding.setSurfaceSize(null));
    Prefs().reduceVibrationFeedback = false;
    Prefs().autoHideBottomBar = true;
    final clicks = <dynamic>[];
    var unsupported = false;
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        clicks.add(call.arguments);
        if (unsupported) throw PlatformException(code: 'unsupported');
      }
      return null;
    });
    addTearDown(() =>
        messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await t.pumpWidget(host(liquid: true));
    await t.pumpAndSettle();

    Finder tab(String name) => find.byKey(ValueKey('tab-$name'));
    final bar = find.byType(LiquidSelector);
    final motion =
        find.descendant(of: bar, matching: find.byType(LiquidMotion));
    final state = t.state(motion);
    final y = t.getCenter(bar).dy;
    final controller = t
        .widget<BottomBarScrollControllerProvider>(
            find.byType(BottomBarScrollControllerProvider))
        .scrollController;
    final left = t.getCenter(tab('home'));
    final right = t.getCenter(tab('search'));
    await t.tap(tab('home'));
    await t.pumpAndSettle();
    expect(clicks, isEmpty);
    await t.tap(tab('search'));
    await t.pump();
    expect(t.getCenter(bar).dy, closeTo(y, .01));
    expect(t.state(motion), same(state));
    await t.pump(const Duration(milliseconds: 16));
    await t.pump(const Duration(milliseconds: 48));
    final lens = t.widget<TabLensContent>(find.byType(TabLensContent));
    final x = t.getTopLeft(bar).dx + lens.shape.center.dx;
    expect(x, inExclusiveRange(left.dx, right.dx));
    expect(t.getCenter(bar).dy, closeTo(y, .01));
    expect(controller.positions.length, 1);
    await t.tap(tab('store'));
    await t.pumpAndSettle();
    expect(t.state(motion), same(state));
    expect(t.widget<LiquidSelector>(bar).selected, 2);
    expect(clicks, List.filled(2, 'HapticFeedbackType.selectionClick'));

    final hold = await t.startGesture(left);
    await t.pump(const Duration(milliseconds: 160));
    await hold.cancel();
    await t.pumpAndSettle();
    expect(t.widget<LiquidSelector>(bar).selected, 2);
    expect(clicks.length, 2);

    final drag = await t.startGesture(t.getCenter(tab('store')));
    await drag.moveBy(const Offset(-50, 0));
    await drag.moveTo(left);
    await t.pump();
    expect(t.widget<LiquidMotion>(motion).tracking, isTrue);
    expect(clicks.length, 2);
    await drag.up();
    await t.pumpAndSettle();
    expect(t.widget<LiquidSelector>(bar).selected, 0);
    expect(clicks.length, 3);
    Prefs().reduceVibrationFeedback = true;
    await t.tap(tab('store'));
    await t.pumpAndSettle();
    expect(clicks.length, 3);
    // Back from a scrolled catalog must not leave the empty home without tabs.
    await t.binding.setSurfaceSize(const Size(390, 450));
    await t.pumpAndSettle();
    await t.dragFrom(const Offset(160, 260), const Offset(0, -140));
    await t.pumpAndSettle();
    expect(t.getCenter(bar).dy, greaterThan(450));
    Prefs().reduceVibrationFeedback = false;
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(tab('home').hitTestable(), findsOneWidget);
    expect(clicks.length, 3);
    unsupported = true;
    await t.tap(tab('search'));
    await t.pumpAndSettle();
    expect(clicks, List.filled(4, 'HapticFeedbackType.selectionClick'));
    expect(t.takeException(), isNull);
  });
}
