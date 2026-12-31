import 'dart:convert';

import 'package:anx_reader/config/shared_preference_provider.dart';
import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/main.dart' show navigatorKey;
import 'package:anx_reader/models/book.dart';
import 'package:anx_reader/models/tag.dart';
import 'package:anx_reader/providers/book_list.dart';
import 'package:anx_reader/providers/tags.dart';
import 'package:anx_reader/service/esj/catalog.dart';
import 'package:anx_reader/service/esj/catalog_client.dart';
import 'package:anx_reader/service/esj/client.dart';
import 'package:anx_reader/service/esj/library.dart';
import 'package:anx_reader/ui/app_shell.dart';
import 'package:anx_reader/ui/book_row.dart';
import 'package:anx_reader/ui/pages/esj/store.dart';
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
        esjListingProvider(EsjCatalog.originals)
            .overrideWith((ref) async => const EsjListing([])),
        esjSavedBooksProvider.overrideWith((ref) async => []),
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

  test(
      'ESJ public listings and nested directories retain verified links in order',
      () {
    final listing = EsjCatalog.parseListing(EsjCatalog.originals, """
      <h1>原創小說</h1>
      <div class="card"><h5 class="card-title"><a href="/detail/100.html">Sample Book</a></h5></div>
      <div class="card"><h5 class="card-title"><a href="https://example.com/detail/101.html">Other site</a></h5></div>
      <div id="page-selection"></div>
      <script>\$('#page-selection').bootpag({
          total: 3, page: 1, maxVisible: 10, href: "/list-21/{{number}}.html"
      });</script>
    """);
    expect(listing.books.single.id, '100');
    expect(listing.next?.path, '/list-21/2.html');

    final search = EsjCatalog.search('樣本');
    expect(search.pathSegments.take(2), ['tags', '樣本']);
    expect(search.path, endsWith('/'));
    expect(EsjCatalog.parseListing(search, """
      <h1>搜尋結果：樣本</h1><div id="page-selection"></div>
      <script>\$('#page-selection').bootpag({total: 0, page: 1});</script>
    """).books, isEmpty);

    final searchResults = EsjCatalog.parseListing(search, """
      <h1>搜尋結果：樣本</h1>
      <div class="card">
        <h5 class="card-title"><a href="/detail/100.html">Sample Book</a></h5>
        <div class="main-img">
          <img src="/assets/img/empty.jpg" data-src="//p.sda1.dev/sample%20cover.png?size=240&amp;v=2#ignore">
        </div>
      </div>
      <div id="page-selection">
        <div class="next"><a href="/tags-21/其他/2.html">Next</a></div>
      </div>
      <script>\$('#page-selection').bootpag({
          total: 2, page: 1, href: "/tags-21/樣本/{{number}}.html"
      });</script>
    """);
    expect(searchResults.next?.pathSegments, ['tags-21', '樣本', '2.html']);
    expect(EsjCatalog.matchesPage(search, searchResults.next!), isFalse);
    expect(searchResults.books.single.cover.toString(),
        'https://p.sda1.dev/sample%20cover.png?size=240&v=2');
    expect(
      () => EsjCatalog.parseListing(search, '<h1>搜尋結果：其他</h1>'),
      throwsA(isA<EsjCatalogFailure>().having(
        (error) => error.issue,
        'issue',
        EsjCatalogIssue.changed,
      )),
    );
    expect(
        EsjCatalog.coverAddress(search, 'https://u@p.sda1.dev/a.png'), isNull);
    expect(EsjCatalog.coverAddress(search, '/assets/img/empty.jpg'), isNull);
    expect(
        EsjCatalog.coverAddress(search, '/assets/img/nophoto.png?v=1'), isNull);
    expect(EsjCatalog.coverAddress(search, 'https://127.0.0.1/a.png'), isNull);

    final book = listing.books.single;
    final detail = EsjCatalog.parseDetail(book.url, book, """
      <div class="book-detail"><h2>Sample Book</h2></div>
      <ul class="book-detail"><li><strong>作者:</strong> Sample Author</li></ul>
      <div id="details"><div class="description"><p>Original fixture.</p></div></div>
      <div id="chapterList">
        <details><summary>Volume One</summary>
          <a href="/forum/100/202.html">First in site order</a>
          <p class="non">Note <a href="/forum/100/208.html">not a chapter</a></p>
          <details><summary>Part Two</summary>
            <a href="/forum/200/203.html">Wrong book</a>
            <a href="/forum/100/201.html">Second in site order</a>
          </details>
        </details>
      </div>
    """);
    expect(detail.book.author, 'Sample Author');
    expect(detail.synopsis, 'Original fixture.');
    final volume = detail.contents.single as EsjVolume;
    expect(volume.items.map((entry) => entry.title), [
      'First in site order',
      'Note not a chapter',
      'Part Two',
    ]);
    expect(
        ((volume.items.last as EsjVolume).items.single as EsjChapter).url.path,
        '/forum/100/201.html');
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
