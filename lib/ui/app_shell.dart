import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/ui/pages/esj/catalog_widgets.dart';
import 'package:anx_reader/ui/pages/esj/store.dart';
import 'package:anx_reader/ui/pages/esj_account.dart';
import 'package:anx_reader/ui/pages/library.dart';
import 'package:anx_reader/ui/pages/settings.dart';
import 'package:anx_reader/ui/pages/start.dart';
import 'package:anx_reader/ui/scroll.dart';
import 'package:anx_reader/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

class EsjShell extends StatefulWidget {
  const EsjShell({super.key});

  @override
  State<EsjShell> createState() => _EsjShellState();
}

class _EsjShellState extends State<EsjShell> {
  final _titles = List.generate(5, (_) => GlassLargeTitleController());
  final _search = TextEditingController();
  final _submitted = ValueNotifier<String>('');
  final _focus = FocusNode();
  final _storeResults = GlobalKey<EsjListContentState>();
  int _tab = 0;
  bool _searching = false;
  bool _onlineSearch = false;

  void _toggleSearch(bool active) {
    if (active == _searching) return;
    if (!active) {
      _focus.unfocus();
      _search.clear();
      _submitted.value = '';
      _onlineSearch = false;
    }
    setState(() => _searching = active);
  }

  void _submitSearch(String value) {
    _focus.unfocus();
    if (_onlineSearch) {
      _submitted.value = value.trim();
      if (_search.text.trim() != _submitted.value) {
        _search.text = _submitted.value;
      }
    }
  }

  void _select(int index) {
    if (_searching) _toggleSearch(false);
    if (index != _tab) setState(() => _tab = index);
  }

  @override
  void dispose() {
    for (final title in _titles) {
      title.dispose();
    }
    _focus.dispose();
    _search.dispose();
    _submitted.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = L10n.of(context);
    final searchLabel = strings.contextMenuSearch;
    final labels = [
      strings.esjHome,
      strings.navBarBookshelf,
      strings.esjStore,
      strings.navBarSettings,
    ];
    const icons = [
      CupertinoIcons.house,
      CupertinoIcons.book,
      CupertinoIcons.square_grid_2x2,
      CupertinoIcons.gear_alt,
    ];
    const activeIcons = [
      CupertinoIcons.house_fill,
      CupertinoIcons.book_fill,
      CupertinoIcons.square_grid_2x2_fill,
      CupertinoIcons.gear_alt_fill,
    ];
    final page = _searching ? labels.length : _tab;
    final title = _searching ? searchLabel : labels[_tab];
    final titleController = _titles[page];

    final grouped = !_searching && _tab == 3;
    final store = !_searching && _tab == 2;
    final selectedQuality = EsjTheme.selectedQuality;
    final bottomBar = GlassTabBar.searchable(
      tabs: [
        for (var i = 0; i < labels.length; i++)
          GlassTab(
            label: labels[i],
            icon: Icon(icons[i]),
            activeIcon: Icon(activeIcons[i]),
          ),
      ],
      quality: selectedQuality,
      backgroundQuality: selectedQuality == GlassQuality.premium
          ? GlassQuality.standard
          : GlassQuality.minimal,
      whitenAtBottom: false,
      selectedIndex: _tab,
      onTabSelected: _select,
      isSearchActive: _searching,
      barHeight: 60,
      verticalPadding: 10,
      horizontalPadding: 14,
      tabWidth: MediaQuery.sizeOf(context).width > 600 ? 92 : null,
      selectedIconColor: EsjTheme.accent(context),
      selectedLabelColor: EsjTheme.accent(context),
      unselectedIconColor: EsjTheme.secondary(context),
      unselectedLabelColor: EsjTheme.secondary(context),
      searchConfig: GlassSearchBarConfig(
        onSearchToggle: _toggleSearch,
        hintText:
            _onlineSearch ? strings.esjCatalogSearch : strings.esjLocalSearch,
        controller: _search,
        focusNode: _focus,
        autoFocusOnExpand: true,
        enableIMEPersonalizedLearning: false,
        onSubmitted: _submitSearch,
        onTapOutside: (_) => _focus.unfocus(),
        cancelButtonSemanticLabel: strings.commonCancel,
      ),
    );

    final topBar = GlassAppBar.pinned(
      title: Text(title),
      surfaceStyle: store
          ? GlassAppBarSurfaceStyle.fullBlur
          : GlassAppBarSurfaceStyle.transparent,
      largeTitleController: titleController,
      backButton: false,
      toolbarHeight: grouped || store ? 44 : 30,
      buttonSize: grouped || store ? 44 : null,
      actions: [
        if (store) esjSectionsMenu(context),
        if (grouped)
          GlassBarItem.custom(
            id: 'esj-account',
            label: strings.esjAccountTitle,
            child: const EsjAccountAvatar(size: 34),
            onTap: () => openEsjAccount(context),
          ),
      ],
    );

    return EsjTheme(
      grouped: grouped,
      child: PopScope<void>(
        canPop: !_searching && _tab == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          if (_searching) {
            _toggleSearch(false);
          } else {
            _select(0);
          }
        },
        child: GlassScaffold(
          backgroundColor: EsjTheme.background(context, grouped: grouped),
          enableBackgroundSampling: false,
          edgeStyle: GlassScrollEdgeStyle.soft,
          topEdgeFadeExtent: 8,
          bottomEdgeFadeExtent: 12,
          resizeToAvoidBottomInset: true,
          appBar: topBar,
          body: EsjScroll(
            key: PageStorageKey(page),
            title: title,
            controller: titleController,
            topBarHeight: topBar.preferredSize.height,
            bottomBarHeight: bottomBar.preferredSize.height,
            onRefresh: store
                ? () async => _storeResults.currentState?.refresh()
                : null,
            sliver: switch (page) {
              0 => StartContent(openLibrary: () => _select(1)),
              1 => const LibraryContent(),
              2 => StoreContent(resultsKey: _storeResults),
              3 => const SettingsContent(),
              _ => SearchContent(
                  query: _search,
                  submitted: _submitted,
                  online: _onlineSearch,
                  onSourceChanged: (online) {
                    _submitted.value = '';
                    setState(() => _onlineSearch = online);
                  },
                  onSubmit: _submitSearch,
                ),
            },
          ),
          bottomBar: bottomBar,
        ),
      ),
    );
  }
}
