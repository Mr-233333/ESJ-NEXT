import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:anx_reader/service/esj/catalog.dart';
import 'package:anx_reader/service/esj/client.dart';
import 'package:anx_reader/utils/platform_utils.dart';
import 'package:dio/dio.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

typedef CatalogPage = ({Uri url, String html, bool? signedIn});

/// Visits a single metadata document using the original site's native session.
Future<CatalogPage> visitCatalog(Uri expected, CancelToken cancel) async {
  const budget = Duration(seconds: 28);
  final done = Completer<CatalogPage>();
  var navigation = 0;
  int? httpStatus;

  void fail(EsjCatalogIssue issue) {
    if (!done.isCompleted) done.completeError(EsjCatalogFailure(issue));
  }

  bool check(Uri? uri) {
    if (EsjClient.trusts(uri)) {
      if (uri!.path == EsjClient.loginPath) {
        fail(EsjCatalogIssue.signIn);
      } else if (EsjCatalog.matchesPage(expected, uri)) {
        return true;
      } else {
        fail(EsjCatalogIssue.changed);
      }
    } else {
      fail(EsjCatalogIssue.blocked);
    }
    return false;
  }

  final restoreLogging = EsjClient.suspendDebugLogging();
  try {
    final view = HeadlessInAppWebView(
      initialUrlRequest: URLRequest(
        url: WebUri(expected.toString()),
        headers: const {'Cache-Control': 'no-cache, no-store'},
        cachePolicy: URLRequestCachePolicy.RELOAD_IGNORING_LOCAL_CACHE_DATA,
      ),
      initialSettings: EsjClient.settings()
        ..blockNetworkImage = true
        ..contentBlockers = AnxPlatform.isAndroid
            ? []
            : [
                ContentBlocker(
                  trigger: ContentBlockerTrigger(
                    urlFilter: '^https?://',
                    unlessDomain: [EsjClient.host],
                  ),
                  action: ContentBlockerAction(
                    type: ContentBlockerActionType.BLOCK,
                  ),
                ),
                ContentBlocker(
                  trigger: ContentBlockerTrigger(
                    urlFilter: '.*',
                    resourceType: [
                      ContentBlockerTriggerResourceType.IMAGE,
                      ContentBlockerTriggerResourceType.STYLE_SHEET,
                      ContentBlockerTriggerResourceType.SCRIPT,
                      ContentBlockerTriggerResourceType.FONT,
                      ContentBlockerTriggerResourceType.MEDIA,
                      ContentBlockerTriggerResourceType.SVG_DOCUMENT,
                      ContentBlockerTriggerResourceType.RAW,
                    ],
                  ),
                  action: ContentBlockerAction(
                    type: ContentBlockerActionType.BLOCK,
                  ),
                ),
              ],
      shouldOverrideUrlLoading: (_, action) =>
          !action.isForMainFrame || check(action.request.url)
              ? NavigationActionPolicy.ALLOW
              : NavigationActionPolicy.CANCEL,
      shouldInterceptRequest: (_, request) async {
        // The site renders these metadata documents in the initial HTML.
        if (request.isForMainFrame == true && check(request.url)) return null;
        return WebResourceResponse(
          statusCode: 403,
          reasonPhrase: 'Forbidden',
          contentType: 'text/plain',
          data: Uint8List(0),
        );
      },
      onLoadStart: (controller, url) {
        if (url == null || url.toString() == 'about:blank') return;
        navigation++;
        httpStatus = null;
        if (!check(url)) {
          unawaited(controller.stopLoading().catchError((Object _) {}));
        }
      },
      onReceivedHttpError: (_, request, response) {
        if (request.isForMainFrame == true) httpStatus = response.statusCode;
      },
      onReceivedError: (_, request, error) {
        if (request.isForMainFrame != true || httpStatus != null) return;
        fail(EsjClient.loadError(error) == EsjProblem.certificate
            ? EsjCatalogIssue.certificate
            : EsjCatalogIssue.network);
      },
      onReceivedServerTrustAuthRequest: (_, challenge) => EsjClient.serverTrust(
        challenge,
        (_) => fail(EsjCatalogIssue.certificate),
      ),
      onLoadStop: (controller, url) async {
        if (done.isCompleted ||
            url == null ||
            url.toString() == 'about:blank' ||
            !check(url)) {
          return;
        }
        final started = navigation;
        final issue = _httpIssue(httpStatus);
        try {
          final path = jsonEncode(Uri.decodeComponent(url.path));
          final mode = EsjCatalog.isListing(expected) ? 'listing' : 'detail';
          final Object? payload = await controller.evaluateJavascript(
            source: '($_snapshot)($path, "$mode")',
          );
          if (done.isCompleted || started != navigation) return;
          if (payload == 'challenge') {
            fail(EsjCatalogIssue.challenge);
          } else if (payload == 'login') {
            fail(EsjCatalogIssue.signIn);
          } else if (issue != null) {
            fail(issue);
          } else if (payload is String && payload.length <= 6 * 1024 * 1024) {
            final data = jsonDecode(payload);
            if (data is Map && data['html'] is String) {
              done.complete((
                url: url,
                html: data['html'] as String,
                signedIn: data['signedIn'] as bool?,
              ));
            } else {
              fail(EsjCatalogIssue.changed);
            }
          } else {
            fail(EsjCatalogIssue.changed);
          }
        } catch (_) {
          if (started == navigation) fail(issue ?? EsjCatalogIssue.changed);
        }
      },
    );

    final timer = Timer(budget, () {
      fail(_httpIssue(httpStatus) ?? EsjCatalogIssue.timeout);
    });
    unawaited(cancel.whenCancel.then((_) => fail(EsjCatalogIssue.network)));
    final started = view.run().then((_) => true, onError: (Object _) {
      fail(EsjCatalogIssue.network);
      return false;
    });
    try {
      return await done.future;
    } finally {
      timer.cancel();
      final cleanup = started.then((running) async {
        if (running) await view.dispose();
      }).catchError((Object _) {});
      await cleanup.timeout(const Duration(seconds: 2), onTimeout: () {});
    }
  } finally {
    restoreLogging();
  }
}

EsjCatalogIssue? _httpIssue(int? status) => switch (status ?? 0) {
      401 => EsjCatalogIssue.signIn,
      403 || 429 || 451 => EsjCatalogIssue.restricted,
      404 || 410 => EsjCatalogIssue.missing,
      >= 500 => EsjCatalogIssue.network,
      >= 400 => EsjCatalogIssue.changed,
      _ => null,
    };

// Pass only metadata fields from the validated document. Never read cookies,
// account identifiers, or the document's complete HTML.
const _snapshot = r'''
(path, mode) => {
  if (location.origin !== 'https://www.esjzone.one' ||
      window.top !== window ||
      decodeURIComponent(location.pathname) !== path) return null;
  if (document.querySelector('#challenge-form, #cf-challenge-running, script[src*="/cdn-cgi/challenge-platform/"]') ||
      (document.title.startsWith('Just a moment') && document.querySelector('#challenge-stage'))) {
    return 'challenge';
  }
  if (document.querySelector('form.login-box') ||
      (!document.querySelector('.book-detail h2, .card-title, #page-selection') &&
        Array.from(document.scripts).some(script =>
          /^\s*(?:window\.)?location(?:\.href)?\s*=\s*['"]\/my\/login['"];?\s*$/.test(script.textContent)))) {
    return 'login';
  }

  const account = document.querySelector('a.account-link[href="/my/profile.html"] .user-name');
  const signedIn = account ? Boolean(account.textContent.trim()) : null;
  const clean = node => {
    if (!node) return '';
    const copy = node.cloneNode(true);
    for (const element of copy.querySelectorAll('script, style, iframe, form, input')) element.remove();
    for (const element of [copy, ...copy.querySelectorAll('*')]) {
      for (const attribute of Array.from(element.attributes)) {
        if (!['class', 'id', 'href', 'src', 'data-src', 'data-title', 'rel'].includes(attribute.name)) {
          element.removeAttribute(attribute.name);
        }
      }
    }
    return copy.outerHTML;
  };
  const take = selector => clean(document.querySelector(selector));
  const all = selector => Array.from(document.querySelectorAll(selector), clean).join('');

  let html;
  if (mode === 'listing') {
    const cards = Array.from(document.querySelectorAll('.card .card-title'), heading => {
      const card = heading.closest('.card');
      const images = Array.from(card.querySelectorAll('.main-img [data-src], .main-img img'), clean).join('');
      return '<div class="card">' + clean(heading) +
        clean(card.querySelector('.card-author')) +
        '<div class="main-img">' + images + '</div></div>';
    }).join('');
    const popular = Array.from(document.querySelectorAll('.widget-title'))
      .find(node => node.textContent.trim() === '熱門搜尋');
    const tags = popular ? '<div>' + clean(popular) +
      Array.from(popular.parentElement.querySelectorAll('a.tag'), clean).join('') + '</div>' : '';
    const config = Array.from(document.scripts, script =>
      script.textContent.match(/#page-selection['"]\)\.bootpag\(\{[\s\S]*?\}\s*\);/)?.[0])
      .find(Boolean);
    html = take('h1') + cards + tags + take('#page-selection') +
      (config ? '<script>' + config + '</script>' : '');
  } else {
    html = '<div class="book-detail">' + take('.book-detail h2') + '</div>' +
      take('ul.book-detail') + '<div id="details">' +
      take('#details .description') + '</div>' + take('#chapterList') +
      '<div class="product-gallery">' + all('.product-gallery img, .product-gallery [data-src]') +
      '</div><div class="offcanvas-wrapper">' +
      all('.offcanvas-wrapper section.widget-tags') + '</div>';
  }
  return html.length <= 5 * 1024 * 1024 ? JSON.stringify({html, signedIn}) : null;
}
''';
