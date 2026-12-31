import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:anx_reader/utils/platform_utils.dart';
import 'package:flutter/foundation.dart' show VoidCallback, kDebugMode;
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

enum EsjProblem {
  network,
  certificate,
  blocked,
  timeout,
  challenge,
  unknownPage
}

class EsjProfile {
  const EsjProfile(this.nickname, this.avatar);

  final String nickname;
  final Uint8List? avatar;
}

class EsjPageResult {
  const EsjPageResult.signedIn(EsjProfile value)
      : profile = value,
        redirecting = false,
        signedOut = false,
        problem = null;

  const EsjPageResult.signedOut()
      : profile = null,
        redirecting = false,
        signedOut = true,
        problem = null;

  const EsjPageResult.unavailable(EsjProblem value)
      : profile = null,
        redirecting = false,
        signedOut = false,
        problem = value;

  const EsjPageResult.guestRedirect()
      : profile = null,
        redirecting = true,
        signedOut = false,
        problem = null;

  final EsjProfile? profile;
  final bool redirecting;
  final bool signedOut;
  final EsjProblem? problem;
}

class EsjClient {
  static const origin = 'https://www.esjzone.one';
  static const host = 'www.esjzone.one';
  static const loginPath = '/my/login';
  static const profilePath = '/my/profile.html';
  static const timeout = Duration(seconds: 15);

  static int _privateViews = 0;
  static bool _restoreDebugLogging = false;

  /// Plugin debug logs normally include raw WebView events. Suspend them
  /// while an account view is active without changing WebView behavior.
  static VoidCallback suspendDebugLogging() {
    if (!kDebugMode) return () {};
    final debug = PlatformInAppWebViewController.debugLoggingSettings;
    if (_privateViews++ == 0) {
      _restoreDebugLogging = debug.enabled;
      debug.enabled = false;
    }
    return () {
      if (--_privateViews == 0) debug.enabled = _restoreDebugLogging;
    };
  }

  static URLRequest request(String path) => URLRequest(
        url: WebUri(Uri.https(host, path).toString()),
        headers: const {'Cache-Control': 'no-cache, no-store'},
        cachePolicy: URLRequestCachePolicy.RELOAD_IGNORING_LOCAL_CACHE_DATA,
      );

  static bool trusts(Uri? url) =>
      url != null &&
      url.scheme == 'https' &&
      url.host == host &&
      url.port == 443 &&
      url.userInfo.isEmpty;

  static InAppWebViewSettings settings() => InAppWebViewSettings(
        incognito: false,
        cacheMode: CacheMode.LOAD_NO_CACHE,
        useShouldOverrideUrlLoading: true,
        useShouldInterceptRequest: AnxPlatform.isAndroid,
        javaScriptBridgeEnabled: false,
        javaScriptCanOpenWindowsAutomatically: false,
        thirdPartyCookiesEnabled: false,
        allowFileAccess: false,
        allowContentAccess: false,
        mixedContentMode: MixedContentMode.MIXED_CONTENT_NEVER_ALLOW,
        disableDefaultErrorPage: true,
        useOnDownloadStart: true,
      );

  static NavigationActionPolicy navigationPolicy(
    NavigationAction action,
    void Function() onBlocked,
  ) {
    if (!action.isForMainFrame || trusts(action.request.url)) {
      return NavigationActionPolicy.ALLOW;
    }
    onBlocked();
    return NavigationActionPolicy.CANCEL;
  }

  // Android's navigation delegate does not see main-frame POST requests.
  static Future<WebResourceResponse?> restrictMainFrame(
    InAppWebViewController controller,
    WebResourceRequest request,
  ) async {
    if (request.isForMainFrame != true || trusts(request.url)) return null;
    return WebResourceResponse(
      statusCode: 403,
      reasonPhrase: 'Forbidden',
      contentType: 'text/plain',
      data: Uint8List(0),
    );
  }

  static EsjProblem loadError(WebResourceError error) {
    final certificateErrors = {
      WebResourceErrorType.FAILED_SSL_HANDSHAKE,
      WebResourceErrorType.SECURE_CONNECTION_FAILED,
      WebResourceErrorType.SERVER_CERTIFICATE_HAS_BAD_DATE,
      WebResourceErrorType.SERVER_CERTIFICATE_UNTRUSTED,
      WebResourceErrorType.SERVER_CERTIFICATE_HAS_UNKNOWN_ROOT,
      WebResourceErrorType.SERVER_CERTIFICATE_NOT_YET_VALID,
    };
    return certificateErrors.contains(error.type)
        ? EsjProblem.certificate
        : EsjProblem.network;
  }

  static ServerTrustAuthResponse? serverTrust(
    ServerTrustChallenge challenge,
    void Function(EsjProblem) onFailure,
  ) {
    // WKWebView presents this callback for valid certificates as well.
    // A null response delegates to the native trust evaluator.
    if (!AnxPlatform.isAndroid) return null;
    if (challenge.protectionSpace.host == host) {
      onFailure(EsjProblem.certificate);
    }
    return ServerTrustAuthResponse(
        action: ServerTrustAuthResponseAction.CANCEL);
  }

  static Future<EsjPageResult> inspect(
    InAppWebViewController controller,
    Uri url,
  ) async {
    if (!trusts(url)) {
      return const EsjPageResult.unavailable(EsjProblem.blocked);
    }
    try {
      final data = await controller
          .evaluateJavascript(source: _profileScript)
          .timeout(timeout);
      return decodeSnapshot(url, data);
    } on TimeoutException {
      return const EsjPageResult.unavailable(EsjProblem.timeout);
    } catch (_) {
      return const EsjPageResult.unavailable(EsjProblem.unknownPage);
    }
  }

  /// Consumes only the small, typed snapshot returned by the fixed site query.
  static EsjPageResult decodeSnapshot(Uri url, Object? data) {
    const unknown = EsjPageResult.unavailable(EsjProblem.unknownPage);
    if (!trusts(url)) {
      return const EsjPageResult.unavailable(EsjProblem.blocked);
    }
    if (data is! String || data.length > 50000) return unknown;
    final Object? parsed;
    try {
      parsed = jsonDecode(data);
    } on FormatException {
      return unknown;
    }
    if (parsed is! Map || parsed['path'] != url.path) return unknown;
    if (parsed['kind'] == 'challenge') {
      return const EsjPageResult.unavailable(EsjProblem.challenge);
    }
    if (url.path == loginPath && parsed['kind'] == 'login') {
      return const EsjPageResult.signedOut();
    }
    if (url.path != profilePath) return unknown;
    if (parsed['kind'] == 'guestRedirect') {
      return const EsjPageResult.guestRedirect();
    }
    if (parsed['kind'] != 'profile') return unknown;

    final name = parsed['nickname'];
    if (name is! String || name.trim().isEmpty || name.length > 160) {
      return unknown;
    }
    final encoded = parsed['avatar'];
    Uint8List? avatar;
    if (encoded is String && encoded.length <= 48000) {
      try {
        final bytes = base64Decode(encoded);
        if (bytes.length > 3 && bytes[0] == 0xff && bytes[1] == 0xd8) {
          avatar = bytes;
        }
      } on FormatException {
        // A missing or malformed avatar leaves the local placeholder in place.
      }
    }
    return EsjPageResult.signedIn(EsjProfile(name.trim(), avatar));
  }

  VoidCallback? _cancelVisit;

  void cancelCheck() => _cancelVisit?.call();

  Future<EsjPageResult> check() => _readProfile(signOut: false);

  Future<EsjPageResult> _readProfile({required bool signOut}) async {
    final restoreLogging = suspendDebugLogging();
    try {
      return await _visitProfile(signOut: signOut);
    } catch (_) {
      return const EsjPageResult.unavailable(EsjProblem.network);
    } finally {
      restoreLogging();
    }
  }

  Future<({bool remote, bool local})> signOut() async {
    final result = await _readProfile(signOut: true);
    var local = false;
    try {
      local = await _clearSiteCookies();
    } catch (_) {
      // The native cookie store could not confirm the scoped cleanup.
    }
    return (remote: result.signedOut, local: local);
  }

  Future<EsjPageResult> _visitProfile({required bool signOut}) async {
    const unknown = EsjPageResult.unavailable(EsjProblem.unknownPage);
    final done = Completer<EsjPageResult>();
    var navigation = 0;
    var httpFailed = false;
    var requestedSignOut = false;
    var verifyingSignOut = false;

    void finish(EsjPageResult result) {
      if (!done.isCompleted) done.complete(result);
    }

    final view = HeadlessInAppWebView(
      initialUrlRequest: request(profilePath),
      initialSettings: settings(),
      shouldOverrideUrlLoading: (_, action) => navigationPolicy(
        action,
        () => finish(
          const EsjPageResult.unavailable(EsjProblem.blocked),
        ),
      ),
      shouldInterceptRequest: restrictMainFrame,
      onLoadStart: (controller, url) {
        navigation++;
        httpFailed = false;
        if (url != null && !trusts(url)) {
          finish(const EsjPageResult.unavailable(EsjProblem.blocked));
          unawaited(controller.stopLoading().catchError((Object _) {}));
        }
      },
      onReceivedError: (_, request, error) {
        if (request.isForMainFrame == true) {
          finish(EsjPageResult.unavailable(loadError(error)));
        }
      },
      onReceivedHttpError: (_, request, response) {
        if (request.isForMainFrame == true) httpFailed = true;
      },
      onReceivedServerTrustAuthRequest: (_, challenge) => serverTrust(
        challenge,
        (problem) => finish(EsjPageResult.unavailable(problem)),
      ),
      onLoadStop: (controller, url) async {
        if (done.isCompleted || url == null) return;
        final started = navigation;
        try {
          final result = await inspect(controller, url);
          if (done.isCompleted || started != navigation) return;
          if (result.redirecting && !httpFailed) return;
          if (httpFailed && result.problem != EsjProblem.challenge) {
            finish(const EsjPageResult.unavailable(EsjProblem.network));
            return;
          }
          if (requestedSignOut && !verifyingSignOut) {
            if (result.problem == EsjProblem.challenge ||
                result.problem == EsjProblem.blocked) {
              finish(result);
              return;
            }
            verifyingSignOut = true;
            await controller.loadUrl(urlRequest: request(profilePath));
            return;
          }
          if (!signOut || result.profile == null) {
            finish(result);
          } else if (requestedSignOut) {
            finish(unknown);
          } else {
            requestedSignOut = true;
            final clicked =
                await controller.evaluateJavascript(source: _logoutScript);
            if (clicked != true && started == navigation) finish(unknown);
          }
        } catch (_) {
          if (started == navigation) finish(unknown);
        }
      },
    );

    void cancel() => finish(unknown);
    _cancelVisit = cancel;
    final timer = Timer(
      timeout,
      () => finish(const EsjPageResult.unavailable(EsjProblem.timeout)),
    );

    final started = view.run().then((_) => true, onError: (Object _) {
      finish(const EsjPageResult.unavailable(EsjProblem.network));
      return false;
    });

    try {
      return await done.future;
    } finally {
      timer.cancel();
      if (identical(_cancelVisit, cancel)) _cancelVisit = null;
      // Native dispose is a no-op before run completes. Chain cleanup to
      // startup even if the account page closed while the view was mounting.
      final cleanup = started.then((running) async {
        if (running) await view.dispose();
      }).catchError((Object _) {});
      await cleanup.timeout(const Duration(seconds: 2), onTimeout: () {});
    }
  }

  Future<bool> _clearSiteCookies() async {
    final cookies = CookieManager.instance();
    var cleared = true;
    // Include root and account paths for the selected host and parent-domain
    // cookies accessible to it. Cookie values stay in the native store.
    for (final path in ['/', '/my', '/my/']) {
      for (final domain in [null, host, '.$host', '.esjzone.one']) {
        if (domain == null && !AnxPlatform.isAndroid) continue;
        final ok = await cookies.deleteCookies(
          url: WebUri('$origin$profilePath'),
          path: path,
          domain: domain,
        );
        cleared = cleared && ok;
      }
    }
    if (AnxPlatform.isAndroid) await cookies.flush();
    return cleared;
  }

  static const _profileScript = r'''
(() => {
  if (location.origin !== 'https://www.esjzone.one' || window.top !== window) return null;
  const path = location.pathname;
  const result = kind => JSON.stringify({kind, path});
  if (document.querySelector('#challenge-form, script[src^="/cdn-cgi/challenge-platform/"]')) {
    return result('challenge');
  }
  if (path === '/my/login' && document.querySelector('form.login-box a[data-form="login-box"]')) {
    return result('login');
  }
  if (path !== '/my/profile.html' || document.querySelector('form.login-box')) {
    return result('unknown');
  }
  if (document.body?.childElementCount === 0 &&
      Array.from(document.scripts).some(script =>
        /^\s*window\.location\.href\s*=\s*['"]\/my\/login['"];?\s*$/.test(script.textContent))) {
    return result('guestRedirect');
  }
  const profile = document.querySelector('.user-info-wrapper');
  if (!profile) return result('unknown');
  const account = document.querySelector('a.account-link[href="/my/profile.html"]');
  const nickname = profile.querySelector('.user-data h4')?.textContent.trim()
    || account?.querySelector('.user-name')?.textContent.trim();
  if (!nickname || nickname.length > 160) return result('unknown');

  // Read only the already-loaded, same-origin avatar. A cross-origin or
  // unavailable image falls back to the app's icon; no second HTTP client.
  let avatar;
  const img = profile.querySelector('.user-avatar > img')
    || account?.querySelector('.user-ava > img');
  try {
    if (img?.complete && img.naturalWidth && img.naturalHeight &&
        new URL(img.currentSrc).origin === location.origin) {
      const canvas = document.createElement('canvas');
      const scale = Math.min(128 / img.naturalWidth, 128 / img.naturalHeight, 1);
      canvas.width = Math.max(1, Math.round(img.naturalWidth * scale));
      canvas.height = Math.max(1, Math.round(img.naturalHeight * scale));
      canvas.getContext('2d').drawImage(img, 0, 0, canvas.width, canvas.height);
      avatar = canvas.toDataURL('image/jpeg', .82).split(',')[1];
    }
  } catch (_) {}
  return JSON.stringify({kind: 'profile', path, nickname, avatar});
})()
''';

  static const _logoutScript = r'''
(() => {
  if (location.origin !== 'https://www.esjzone.one' || location.pathname !== '/my/profile.html') {
    return false;
  }
  const signOutLabels = new Set(['登出', '登出帳號', '退出登录', '退出登入', '注销', '登出账号', 'log out', 'logout', 'sign out', 'ログアウト']);
  const controls = document.querySelectorAll(
    '.account a, .account button, .offcanvas-container a, .offcanvas-container button, .user-info-wrapper a, .user-info-wrapper button'
  );
  const control = Array.from(controls).find(node => {
    const label = node.textContent.trim().replace(/\s+/g, ' ').toLowerCase();
    if (!signOutLabels.has(label) || node.disabled) return false;
    const href = node.getAttribute('href');
    if (!href || href.startsWith('#')) return true;
    try {
      return new URL(href, location.href).origin === location.origin;
    } catch (_) {
      return false;
    }
  });
  if (!control) return false;
  control.click();
  return true;
})()
''';
}
