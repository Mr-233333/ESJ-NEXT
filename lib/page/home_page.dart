import 'package:anx_reader/config/shared_preference_provider.dart';
import 'package:anx_reader/dao/database.dart';
import 'package:anx_reader/enums/sync_direction.dart';
import 'package:anx_reader/enums/sync_trigger.dart';
import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/page/home_page/bookshelf_page.dart';
import 'package:anx_reader/providers/iap.dart';
import 'package:anx_reader/providers/sync.dart';
import 'package:anx_reader/service/initialization_check.dart';
import 'package:anx_reader/service/receive_file/receive_share.dart';
import 'package:anx_reader/service/vibration_service.dart';
import 'package:anx_reader/utils/check_update.dart';
import 'package:anx_reader/utils/env_var.dart';
import 'package:anx_reader/utils/get_path/get_temp_dir.dart';
import 'package:anx_reader/utils/load_default_font.dart';
import 'package:anx_reader/utils/log/common.dart';
import 'package:anx_reader/utils/platform_utils.dart';
import 'package:anx_reader/page/home_page/start_page.dart';
import 'package:anx_reader/page/home_page/catalog_page.dart';
import 'package:flutter/services.dart';
import 'package:anx_reader/widgets/common/reader_component_theme.dart';
import 'package:anx_reader/widgets/common/reader_dialog.dart';
import 'package:anx_reader/widgets/settings/about.dart';
import 'package:anx_reader_ui/anx_ui.dart' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_floating_bottom_bar/flutter_floating_bottom_bar.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

WebViewEnvironment? webViewEnvironment;

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => initAnx());
  }

  Future<void> _checkWindowsWebview() async {
    final availableVersion = await WebViewEnvironment.getAvailableVersion();
    AnxLog.info('WebView2 version: $availableVersion');

    if (availableVersion == null) {
      if (!mounted) return;
      showReaderDialog(
        context: context,
        builder: (context) => ReaderDialog(
          title: const Icon(Icons.error),
          content: Text(L10n.of(context).webview2NotInstalled),
          actions: [
            ReaderDialogAction(
              primary: true,
              onPressed: () => {
                launchUrl(
                    Uri.parse(
                        'https://developer.microsoft.com/en-us/microsoft-edge/webview2'),
                    mode: LaunchMode.externalApplication)
              },
              label: L10n.of(context).webview2Install,
            ),
          ],
        ),
      );
    } else {
      webViewEnvironment = await WebViewEnvironment.create(
        settings: WebViewEnvironmentSettings(
            userDataFolder: (await getAnxTempDir()).path),
      );
    }
  }

  void _showDbUpdatedDialog() {
    showReaderDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => ReaderDialog(
        title: Text(L10n.of(context).commonAttention),
        content: Text(L10n.of(context).dbUpdatedTip),
        actions: [
          ReaderDialogAction(
            primary: true,
            onPressed: () {
              Navigator.pop(context);
            },
            label: L10n.of(context).commonOk,
          ),
        ],
      ),
    );
  }

  Future<void> initAnx() async {
    if (EnvVar.enableInAppPurchase) {
      ref.read(iapProvider.future);
    }
    checkUpdate(false);
    InitializationCheck.check();
    if (Prefs().webdavStatus) {
      await Sync().init();
      await Sync().syncData(SyncDirection.both, ref, trigger: SyncTrigger.auto);
    }
    loadDefaultFont();

    if (AnxPlatform.isWindows) {
      await _checkWindowsWebview();
    }

    if (AnxPlatform.isAndroid || AnxPlatform.isIOS || AnxPlatform.isOhos) {
      receiveShareIntent(ref);
    }

    if (DBHelper.updatedDB) {
      _showDbUpdatedDialog();
    }
  }

  @override
  Widget build(BuildContext context) {
    return const HomeNavigation();
  }
}

class HomeNavigation extends StatefulWidget {
  const HomeNavigation({super.key});

  @override
  State<HomeNavigation> createState() => _HomeNavigationState();
}

enum _Tab { home, library, store, search }

class _HomeNavigationState extends State<HomeNavigation> {
  _Tab current = _Tab.home;

  // The plugin has no public show() method. Only reset a hidden bar when
  // leaving a scrolled page via Back or a shortcut to a non-scrollable page.
  bool _barHidden = false;
  Key? _recoveryKey;

  void select(_Tab tab, {bool fromNavigation = false}) {
    if (tab == current) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      current = tab;
      if (_barHidden && !fromNavigation) {
        _barHidden = false;
        _recoveryKey = UniqueKey();
      }
    });
    if (fromNavigation) VibrationService.navigationClick();
  }

  @override
  Widget build(BuildContext context) {
    final strings = L10n.of(context);
    final destinations = [
      ('home', strings.esjHome, ui.AnxGlyph.home),
      ('bookshelf', strings.navBarBookshelf, ui.AnxGlyph.shelf),
      ('store', strings.esjStore, ui.AnxGlyph.book),
      ('search', strings.contextMenuSearch, ui.AnxGlyph.search),
    ];

    Widget page(ScrollController? controller) => switch (current) {
          _Tab.home => StartPage(
              controller: controller, openLibrary: () => select(_Tab.library)),
          _Tab.library => BookshelfPage(controller: controller),
          _Tab.store || _Tab.search => CatalogPage(
              key: ValueKey(current),
              controller: controller,
              search: current == _Tab.search),
        };

    Widget navigation(bool wide) => ReaderComponentTheme.ensure(
          context,
          ui.AnxNavigation(
            items: destinations,
            current: current.index,
            wide: wide,
            onSelect: (index) =>
                select(_Tab.values[index], fromNavigation: true),
          ),
        );

    final dark = Theme.of(context).brightness == Brightness.dark;
    return PopScope<void>(
      canPop: current == _Tab.home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) select(_Tab.home);
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth > 600) {
              return Scaffold(
                extendBody: true,
                body: Row(
                  children: [
                    SafeArea(
                      bottom: false,
                      child: SizedBox(
                        width: 123,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            children: [
                              IconButton(
                                tooltip: L10n.of(context).appAbout,
                                onPressed: openAboutDialog,
                                icon: Image.asset(
                                  'assets/icon/G19.png',
                                  width: 32,
                                  height: 32,
                                ),
                              ),
                              const SizedBox(height: 8),
                              navigation(true),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Expanded(child: page(null)),
                  ],
                ),
              );
            } else {
              return Scaffold(
                extendBody: true,
                body: BottomBar(
                  key: _recoveryKey,
                  onBottomBarHidden: () => _barHidden = true,
                  onBottomBarShown: () => _barHidden = false,
                  width: constraints.maxWidth < 350
                      ? constraints.maxWidth - 20
                      : 330,
                  body: (_, controller) => page(controller),
                  duration: ui.AnxTheme.maybeOf(context)?.motion == false
                      ? Duration.zero
                      : const Duration(milliseconds: 120),
                  hideOnScroll: Prefs().autoHideBottomBar,
                  scrollOpposite: false,
                  curve: Curves.easeIn,
                  barColor: Colors.transparent,
                  iconDecoration: BoxDecoration(
                    color: Prefs().autoHideBottomBar
                        ? Theme.of(context).colorScheme.primary
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(500),
                  ),
                  child: MediaQuery.viewInsetsOf(context).bottom > 0
                      ? const SizedBox.shrink()
                      : navigation(false),
                ),
              );
            }
          },
        ),
      ),
    );
  }
}
