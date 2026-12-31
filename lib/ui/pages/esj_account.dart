import 'dart:async';
import 'dart:typed_data';

import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/service/esj/client.dart';
import 'package:anx_reader/service/esj/session.dart';
import 'package:anx_reader/ui/scroll.dart';
import 'package:anx_reader/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Tooltip;
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

const _serviceName = 'ESJ Zone';

void openEsjAccount(BuildContext context) {
  if (ModalRoute.of(context)?.isCurrent != true) return;
  Navigator.of(context).push(CupertinoPageRoute<void>(
    builder: (_) => const EsjAccountPage(),
  ));
}

class EsjAccountAvatar extends ConsumerWidget {
  const EsjAccountAvatar({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final image = ref.watch(
      esjSessionProvider.select((state) => state.profile?.avatar),
    );
    return _AccountAvatar(size: size, image: image);
  }
}

class _AccountAvatar extends StatelessWidget {
  const _AccountAvatar({required this.size, this.image});

  final double size;
  final Uint8List? image;

  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(
      color: EsjTheme.accent(context).withValues(alpha: .12),
      child: Center(
        child: Icon(
          CupertinoIcons.person_fill,
          size: size * .45,
          color: EsjTheme.accent(context),
        ),
      ),
    );
    final bytes = image;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: ClipOval(
          child: bytes == null
              ? fallback
              : Image.memory(
                  bytes,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => fallback,
                ),
        ),
      ),
    );
  }
}

class EsjAccountSetting extends ConsumerWidget {
  const EsjAccountSetting({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final state = ref.watch(esjSessionProvider);
    final showSignIn = state.profile == null &&
        (state.status == EsjSessionStatus.idle ||
            state.status == EsjSessionStatus.signedOut ||
            state.status == EsjSessionStatus.expired);
    return SettingsGroup(l10n.esjAccount, [
      GlassListTile(
        leading: const EsjAccountAvatar(size: 36),
        title: Text(state.profile?.nickname ??
            (showSignIn ? l10n.esjAccountSignIn : _serviceName)),
        subtitle: Text(_accountStatus(l10n, state)),
        titleStyle: TextStyle(
          fontSize: 16,
          height: 1.35,
          color: EsjTheme.label(context),
        ),
        subtitleStyle: TextStyle(color: EsjTheme.secondary(context)),
        trailing: Icon(
          CupertinoIcons.chevron_forward,
          color: EsjTheme.secondary(context),
          size: 14,
        ),
        contentPadding: const EdgeInsetsDirectional.fromSTEB(14, 10, 15, 10),
        onTap: () => openEsjAccount(context),
      ),
    ]);
  }
}

class EsjAccountPage extends ConsumerStatefulWidget {
  const EsjAccountPage({super.key});

  @override
  ConsumerState<EsjAccountPage> createState() => _EsjAccountPageState();
}

class _EsjAccountPageState extends ConsumerState<EsjAccountPage> {
  late final EsjSession _session;

  @override
  void initState() {
    super.initState();
    _session = ref.read(esjSessionProvider.notifier);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_session.check());
    });
  }

  @override
  void dispose() {
    // Complete the in-flight check after this route has finished disposing.
    scheduleMicrotask(_session.cancelCheck);
    super.dispose();
  }

  Future<void> _signIn() async {
    if (!_session.beginLogin()) return;
    EsjPageResult? result;
    try {
      result =
          await Navigator.of(context).push(CupertinoPageRoute<EsjPageResult>(
        builder: (_) => const _EsjLoginPage(),
      ));
    } finally {
      _session.finishLogin(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final state = ref.watch(esjSessionProvider);
    final profile = state.profile;
    final canSignIn =
        profile == null && state.status != EsjSessionStatus.signOutIncomplete;
    final canSignOut = profile != null ||
        state.status == EsjSessionStatus.unavailable ||
        state.status == EsjSessionStatus.signOutIncomplete;

    return EsjDetailPage(
      title: l10n.esjAccountTitle,
      actions: [
        GlassBarItem.icon(
          icon: const Icon(CupertinoIcons.arrow_clockwise),
          label: l10n.commonRefresh,
          enabled:
              !state.busy && state.status != EsjSessionStatus.signOutIncomplete,
          onTap: () => unawaited(_session.check(requested: true)),
        ),
      ],
      children: [
        GlassContainer.card(
          surfaceStyle: GlassSurfaceStyle.solid,
          color: EsjTheme.surface(context),
          shape: const LiquidRoundedSuperellipse(borderRadius: 21),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _AccountAvatar(size: 72, image: profile?.avatar),
              const SizedBox(height: 12),
              Text(
                profile?.nickname ?? _serviceName,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: EsjTheme.label(context),
                  fontSize: 23,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (profile != null) ...[
                const SizedBox(height: 3),
                Text(
                  _serviceName,
                  style: TextStyle(color: EsjTheme.secondary(context)),
                ),
              ],
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Text(
                  _accountStatus(l10n, state),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: EsjTheme.secondary(context),
                    fontSize: 14,
                  ),
                ),
              ),
              if (state.busy) ...[
                const SizedBox(height: 12),
                const CupertinoActivityIndicator(),
              ] else if (canSignIn) ...[
                const SizedBox(height: 16),
                GlassButton(
                  icon: const Icon(CupertinoIcons.person_crop_circle),
                  label: l10n.esjAccountSignIn,
                  surfaceStyle: GlassSurfaceStyle.solid,
                  style: GlassButtonStyle.prominent,
                  onTap: _signIn,
                ),
              ],
            ],
          ),
        ),
        if (canSignOut && !state.busy) ...[
          const SizedBox(height: 18),
          GlassGroupedSection(
            margin: EdgeInsets.zero,
            color: EsjTheme.surface(context),
            surfaceStyle: GlassSurfaceStyle.solid,
            shape: const LiquidRoundedSuperellipse(borderRadius: 21),
            children: [
              esjSettingsTile(
                context,
                icon: CupertinoIcons.square_arrow_right,
                label: l10n.esjAccountSignOut,
                onTap: () => unawaited(_session.signOut()),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

String _accountStatus(L10n l10n, EsjSessionState state) =>
    switch (state.status) {
      EsjSessionStatus.idle ||
      EsjSessionStatus.signedOut =>
        l10n.esjAccountGuest,
      EsjSessionStatus.checking ||
      EsjSessionStatus.signingIn =>
        l10n.esjAccountChecking,
      EsjSessionStatus.signedIn => l10n.esjAccountVerified,
      EsjSessionStatus.expired => l10n.esjAccountExpired,
      EsjSessionStatus.unavailable => _issue(l10n, state.problem),
      EsjSessionStatus.signingOut => l10n.esjAccountSigningOut,
      EsjSessionStatus.localSignOut => l10n.esjAccountLocalSignOut,
      EsjSessionStatus.signOutIncomplete => l10n.esjAccountSignOutIncomplete,
    };

String _issue(L10n l10n, EsjProblem? problem) => switch (problem) {
      EsjProblem.network => l10n.esjAccountNetwork,
      EsjProblem.certificate => l10n.esjAccountCertificate,
      EsjProblem.blocked => l10n.esjAccountBlocked,
      EsjProblem.timeout => l10n.esjAccountTimeout,
      EsjProblem.challenge => l10n.esjAccountChallenge,
      _ => l10n.esjAccountUnconfirmed,
    };

class _EsjLoginPage extends StatefulWidget {
  const _EsjLoginPage();

  @override
  State<_EsjLoginPage> createState() => _EsjLoginPageState();
}

class _EsjLoginPageState extends State<_EsjLoginPage> {
  InAppWebViewController? _controller;
  Timer? _deadline;
  EsjProblem? _problem;
  int _navigation = 0;
  bool _loading = true;
  bool _untrustedPage = false;
  bool _checkingProfile = false;
  bool _triedLanding = false;
  bool _returning = false;
  bool _showGuestMessage = false;
  bool _httpFailed = false;
  late final VoidCallback _restoreLogging;

  @override
  void initState() {
    super.initState();
    _restoreLogging = EsjClient.suspendDebugLogging();
  }

  @override
  void dispose() {
    _deadline?.cancel();
    _restoreLogging();
    super.dispose();
  }

  void _start(Uri? url) {
    if (!mounted || _returning) return;
    _navigation++;
    _httpFailed = false;
    if (url != null && !EsjClient.trusts(url)) {
      setState(() => _untrustedPage = true);
      _failed(EsjProblem.blocked);
      final controller = _controller;
      if (controller != null) {
        unawaited(controller.stopLoading().catchError((Object _) {}));
      }
      return;
    }
    setState(() {
      _loading = true;
      _showGuestMessage = false;
      _problem = null;
    });
    _deadline?.cancel();
    _deadline = Timer(EsjClient.timeout, () => _failed(EsjProblem.timeout));
  }

  void _failed(EsjProblem problem) {
    _deadline?.cancel();
    if (!mounted || _returning) return;
    setState(() {
      _loading = false;
      _checkingProfile = false;
      if (problem != EsjProblem.network || _problem != EsjProblem.certificate) {
        _problem = problem;
      }
    });
  }

  Future<void> _verify() async {
    if (_checkingProfile || _untrustedPage) return;
    final controller = _controller;
    if (controller == null) return;
    _checkingProfile = true;
    _start(null);
    try {
      await controller.loadUrl(
          urlRequest: EsjClient.request(EsjClient.profilePath));
    } catch (_) {
      _failed(EsjProblem.network);
    }
  }

  Future<void> _loadStopped(InAppWebViewController controller, Uri? url) async {
    if (!mounted || _returning || url == null) return;
    if (!EsjClient.trusts(url)) {
      _start(url);
      return;
    }
    final epoch = _navigation;
    final result = await EsjClient.inspect(controller, url);
    if (!mounted || _returning || epoch != _navigation) return;
    if (result.problem == EsjProblem.challenge) {
      _failed(EsjProblem.challenge);
      return;
    }
    if (_httpFailed) {
      _failed(EsjProblem.network);
      return;
    }
    if (result.redirecting) return;
    if (url.path == '/' && !_triedLanding && !_checkingProfile) {
      _triedLanding = true;
      await _verify();
      return;
    }
    if (result.profile != null) {
      if (ModalRoute.of(context)?.isCurrent != true) return;
      _returning = true;
      _deadline?.cancel();
      Navigator.of(context).pop(result);
      return;
    }
    if (url.path == EsjClient.profilePath && _checkingProfile) {
      _failed(result.problem ?? EsjProblem.unknownPage);
      return;
    }
    _deadline?.cancel();
    setState(() {
      _loading = false;
      _untrustedPage = false;
      _showGuestMessage = _checkingProfile && result.signedOut;
      _checkingProfile = false;
    });
  }

  Future<void> _reloadLogin() async {
    final controller = _controller;
    if (controller == null) return;
    _triedLanding = false;
    _start(null);
    try {
      await controller.loadUrl(
          urlRequest: EsjClient.request(EsjClient.loginPath));
    } catch (_) {
      _failed(EsjProblem.network);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final message = _problem == null
        ? (_showGuestMessage ? l10n.esjAccountUnconfirmed : null)
        : _issue(l10n, _problem);
    return CupertinoPageScaffold(
      backgroundColor: EsjTheme.background(context, grouped: true),
      navigationBar: CupertinoNavigationBar(
        backgroundColor: EsjTheme.background(context, grouped: true),
        middle: const Text(EsjClient.host),
        leading: Tooltip(
          message: l10n.commonCancel,
          child: CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: () {
              if (ModalRoute.of(context)?.isCurrent == true) {
                Navigator.of(context).pop();
              }
            },
            child: const Icon(CupertinoIcons.xmark),
          ),
        ),
        trailing: Tooltip(
          message: l10n.esjAccountCheckLogin,
          child: CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: _loading || _untrustedPage ? null : _verify,
            child: const Icon(CupertinoIcons.check_mark),
          ),
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            if (message != null || _loading)
              Padding(
                padding:
                    const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                child: message == null
                    ? const CupertinoActivityIndicator()
                    : Column(
                        children: [
                          Semantics(
                            liveRegion: true,
                            child: Text(message, textAlign: TextAlign.center),
                          ),
                          if (!_untrustedPage &&
                              (_problem == EsjProblem.network ||
                                  _problem == EsjProblem.timeout))
                            CupertinoButton(
                              onPressed: _reloadLogin,
                              child: Text(l10n.commonRetry),
                            ),
                        ],
                      ),
              ),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  InAppWebView(
                    initialUrlRequest: EsjClient.request(EsjClient.loginPath),
                    initialSettings: EsjClient.settings(),
                    onWebViewCreated: (controller) {
                      _controller = controller;
                      _start(null);
                    },
                    onLoadStart: (_, url) => _start(url),
                    onLoadStop: _loadStopped,
                    shouldOverrideUrlLoading: (_, action) =>
                        EsjClient.navigationPolicy(
                      action,
                      () => _failed(EsjProblem.blocked),
                    ),
                    shouldInterceptRequest: EsjClient.restrictMainFrame,
                    onReceivedError: (_, request, error) {
                      if (request.isForMainFrame == true) {
                        _failed(EsjClient.loadError(error));
                      }
                    },
                    onReceivedHttpError: (_, request, response) {
                      if (request.isForMainFrame == true) _httpFailed = true;
                    },
                    onReceivedServerTrustAuthRequest: (_, challenge) =>
                        EsjClient.serverTrust(challenge, _failed),
                  ),
                  if (_untrustedPage)
                    ColoredBox(
                      color: EsjTheme.background(context, grouped: true),
                      child: Center(
                        child: CupertinoButton(
                          onPressed: _loading ? null : _reloadLogin,
                          child: Text(l10n.esjAccountSignIn),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
