import 'dart:convert';

import 'package:anx_reader/config/shared_preference_provider.dart';
import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/main.dart' show navigatorKey;
import 'package:anx_reader/models/book.dart';
import 'package:anx_reader/models/tag.dart';
import 'package:anx_reader/providers/book_list.dart';
import 'package:anx_reader/providers/tags.dart';
import 'package:anx_reader/service/esj/client.dart';
import 'package:anx_reader/ui/app_shell.dart';
import 'package:anx_reader/ui/book_row.dart';
import 'package:anx_reader/ui/pages/library.dart';
import 'package:anx_reader/ui/pages/settings.dart';
import 'package:anx_reader/ui/pages/start.dart';
import 'package:anx_reader/widgets/common/reader_component_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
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

Widget host({Brightness brightness = Brightness.light}) {
  return LiquidGlassWidgets.wrap(
    adaptiveQuality: true,
    adaptiveConfig: const GlassAdaptiveScopeConfig(
      minQuality: GlassQuality.minimal,
      maxQuality: GlassQuality.minimal,
      initialQuality: GlassQuality.minimal,
    ),
    brightnessResolver: Theme.maybeBrightnessOf,
    theme: const GlassThemeData.minimal(),
    child: ProviderScope(
      overrides: [
        recentBooksProvider.overrideWith((ref) async => []),
        searchableBooksProvider.overrideWith((ref) async => []),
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
          theme: ThemeData(brightness: brightness),
          builder: (_, child) =>
              ReaderComponentTheme(highMaterial: false, child: child!),
          home: const EsjShell(),
        ),
      ),
    ),
  );
}

void main() {
  test('only the trusted account document establishes a session', () {
    final profile = Uri.parse('${EsjClient.origin}${EsjClient.profilePath}');
    final login = Uri.parse('${EsjClient.origin}${EsjClient.loginPath}');

    String snapshot(String path, String kind, {String? nickname}) =>
        jsonEncode({'path': path, 'kind': kind, 'nickname': nickname});

    final member =
        snapshot(profile.path, 'profile', nickname: '  Test reader  ');
    final active = EsjClient.decodeSnapshot(profile, member);
    expect(active.profile?.nickname, 'Test reader');
    expect(active.profile?.avatar, isNull);
    expect(active.signedOut, isFalse);

    final redirect = EsjClient.decodeSnapshot(
      profile,
      snapshot(profile.path, 'guestRedirect'),
    );
    expect(redirect.redirecting, isTrue);
    expect(redirect.signedOut, isFalse);
    expect(
      EsjClient.decodeSnapshot(login, snapshot(login.path, 'login')).signedOut,
      isTrue,
    );
    expect(EsjClient.decodeSnapshot(login, member).profile, isNull);
    expect(
      EsjClient.decodeSnapshot(
        profile,
        snapshot(profile.path, 'challenge'),
      ).problem,
      EsjProblem.challenge,
    );
    expect(
      EsjClient.decodeSnapshot(profile, snapshot(profile.path, 'profile'))
          .problem,
      EsjProblem.unknownPage,
    );
    for (final url in [
      profile.replace(host: 'esjzone.one'),
      profile.replace(scheme: 'http'),
      profile.replace(userInfo: 'not-the-origin'),
      profile.replace(port: 8443),
    ]) {
      expect(EsjClient.decodeSnapshot(url, member).problem, EsjProblem.blocked);
    }
  });

  testWidgets('One glass bar across tabs, independent local search and Back',
      (t) async {
    SharedPreferences.setMockInitialValues({
      'componentMotion': false,
      'componentHighMaterial': true,
    });
    await Prefs().initPrefs();
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final haptics = <MethodCall>[];
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') haptics.add(call);
      return null;
    });
    addTearDown(() =>
        messenger.setMockMethodCallHandler(SystemChannels.platform, null));

    await t.pumpWidget(host());
    await t.pumpAndSettle();
    final nav = find.byType(GlassTabBar);
    GlassTabBar bar() => t.widget<GlassTabBar>(nav);
    final identity = t.state(nav);
    expect(Prefs().glassMaterial, GlassMaterial.standard);
    expect(bar().quality, GlassQuality.standard);
    expect(bar().backgroundQuality, GlassQuality.minimal);
    expect(find.byType(StartContent), findsOneWidget);

    bar().onTabSelected(1);
    await t.pumpAndSettle();
    expect(find.byType(LibraryContent), findsOneWidget);
    expect(t.state(nav), same(identity));
    bar().onTabSelected(1);
    await t.pumpAndSettle();
    expect(t.state(nav), same(identity));

    bar().onTabSelected(2);
    await t.pumpAndSettle();
    expect(find.byType(StoreContent), findsOneWidget);
    bar().onTabSelected(3);
    await t.pumpAndSettle();
    expect(find.byType(SettingsContent), findsOneWidget);

    bar().searchConfig!.onSearchToggle(true);
    await t.pumpAndSettle();
    expect(find.byType(SearchContent), findsOneWidget);
    expect(bar().selectedIndex, 3);
    bar().searchConfig!.controller!.text = 'unknown title';
    await t.pumpAndSettle();
    expect(find.text('书库中没有匹配的书籍'), findsOneWidget);

    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byType(SettingsContent), findsOneWidget);
    expect(t.state(nav), same(identity));
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byType(StartContent), findsOneWidget);
    expect(haptics, isEmpty);
    expect(t.takeException(), isNull);
  });
}
