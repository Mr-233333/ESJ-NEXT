import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:anx_reader/service/esj/catalog.dart';
import 'package:anx_reader/service/esj/client.dart';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final esjCatalogClientProvider = Provider<EsjCatalogClient>((ref) {
  final client = EsjCatalogClient();
  ref.onDispose(client.close);
  return client;
});

final esjListingProvider = FutureProvider.autoDispose.family<EsjListing, Uri>(
  (ref, uri) {
    final token = CancelToken();
    ref.onDispose(token.cancel);
    return ref.watch(esjCatalogClientProvider).list(uri, token);
  },
);

final esjCoverProvider = FutureProvider.autoDispose.family<Uint8List, Uri>(
  (ref, uri) {
    final token = CancelToken();
    ref.onDispose(token.cancel);
    return ref.watch(esjCatalogClientProvider).cover(uri, token);
  },
);

// Bypass the app-wide opt-in for untrusted certificates on WebDAV/user servers.
class _StrictHttpOverrides extends HttpOverrides {}

class EsjCatalogClient {
  EsjCatalogClient() {
    _http.httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () => _StrictHttpOverrides().createHttpClient(null),
    );
  }

  final _http = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 7),
    receiveTimeout: const Duration(seconds: 10),
    responseType: ResponseType.stream,
    followRedirects: false,
    validateStatus: (_) => true,
  ));
  final _listings = <Uri, ({DateTime at, EsjListing data})>{};
  final _covers = <Uri, Uint8List>{};
  int _coverSize = 0;

  void close() => _http.close(force: true);

  void forget(Uri uri) => _listings.remove(uri);

  Future<EsjListing> list(Uri url, CancelToken cancel) async {
    if (!EsjCatalog.isListing(url)) {
      throw const EsjCatalogFailure(EsjCatalogIssue.blocked);
    }
    final cached = _listings[url];
    if (cached != null &&
        DateTime.now().difference(cached.at) < const Duration(minutes: 3)) {
      return cached.data;
    }
    final (finalUrl, html) = await _html(url, cancel);
    final data = EsjCatalog.parseListing(finalUrl, html);
    _listings.remove(url);
    _listings[url] = (at: DateTime.now(), data: data);
    if (_listings.length > 24) _listings.remove(_listings.keys.first);
    return data;
  }

  Future<EsjBookDetail> detail(EsjBook book, CancelToken cancel,
      {bool useSession = false}) async {
    if (EsjCatalog.bookId(book.url) != book.id) {
      throw const EsjCatalogFailure(EsjCatalogIssue.blocked);
    }
    if (useSession) return _sessionDetail(book, cancel);
    final (url, body) = await _html(book.url, cancel);
    return EsjCatalog.parseDetail(url, book, body);
  }

  Future<Uint8List> cover(Uri uri, CancelToken cancel) async {
    if (!EsjCatalog.isCover(uri)) {
      throw const EsjCatalogFailure(EsjCatalogIssue.blocked);
    }
    final existing = _covers.remove(uri);
    if (existing != null) {
      _covers[uri] = existing;
      return existing;
    }
    try {
      final response =
          await _http.getUri<ResponseBody>(uri, cancelToken: cancel);
      final type = response.headers.value(Headers.contentTypeHeader) ?? '';
      if (response.statusCode != 200 ||
          !type.toLowerCase().startsWith('image/')) {
        await _discard(response);
        throw const EsjCatalogFailure(EsjCatalogIssue.missing);
      }
      final data = await _read(response, cancel, maxBytes: 2 * 1024 * 1024);
      while (_covers.isNotEmpty &&
          (_covers.length >= 40 ||
              _coverSize + data.length > 8 * 1024 * 1024)) {
        _coverSize -= _covers.remove(_covers.keys.first)!.length;
      }
      _coverSize -= _covers.remove(uri)?.length ?? 0;
      _covers[uri] = data;
      _coverSize += data.length;
      return data;
    } on DioException catch (error) {
      throw _networkIssue(error);
    }
  }

  Future<(Uri, String)> _html(Uri url, CancelToken cancel) async {
    try {
      // Only continue redirects to a validated public metadata route.
      for (var hop = 0; hop < 3; hop++) {
        final response = await _http.getUri<ResponseBody>(
          url,
          cancelToken: cancel,
          options:
              Options(headers: const {HttpHeaders.acceptHeader: 'text/html'}),
        );
        final status = response.statusCode ?? 0;
        if (status >= 300 && status < 400) {
          final location = response.headers.value(HttpHeaders.locationHeader);
          final next = location == null ? null : url.resolve(location);
          await _discard(response);
          if (EsjClient.trusts(next) && next!.path == EsjClient.loginPath) {
            throw const EsjCatalogFailure(EsjCatalogIssue.signIn);
          }
          if (next == null ||
              (!EsjCatalog.isListing(next) &&
                  EsjCatalog.bookId(next) == null)) {
            throw const EsjCatalogFailure(EsjCatalogIssue.blocked);
          }
          url = next;
          continue;
        }
        if (status == 404 || status == 410 || status == 401) {
          await _discard(response);
          throw EsjCatalogFailure(
              status == 401 ? EsjCatalogIssue.signIn : EsjCatalogIssue.missing);
        }
        final type = response.headers.value(Headers.contentTypeHeader) ?? '';
        if (!type.toLowerCase().contains('text/html')) {
          await _discard(response);
          throw const EsjCatalogFailure(EsjCatalogIssue.changed);
        }
        final bytes = await _read(response, cancel, maxBytes: 2 * 1024 * 1024);
        final html = utf8.decode(bytes, allowMalformed: true);
        if (status != 200) {
          final challenge = html.contains('id="challenge-form"') ||
              html.contains('/cdn-cgi/challenge-platform/');
          throw EsjCatalogFailure(challenge
              ? EsjCatalogIssue.challenge
              : status == 403
                  ? EsjCatalogIssue.blocked
                  : EsjCatalogIssue.network);
        }
        return (url, html);
      }
      throw const EsjCatalogFailure(EsjCatalogIssue.changed);
    } on DioException catch (error) {
      throw _networkIssue(error);
    } on HandshakeException {
      throw const EsjCatalogFailure(EsjCatalogIssue.certificate);
    } on SocketException {
      throw const EsjCatalogFailure(EsjCatalogIssue.network);
    }
  }

  Future<void> _discard(Response<ResponseBody> response) async {
    await response.data?.stream.listen((_) {}).cancel();
  }

  Future<Uint8List> _read(Response<ResponseBody> response, CancelToken cancel,
      {required int maxBytes}) {
    Future<Uint8List> drain() async {
      final result = BytesBuilder(copy: false);
      final stream = response.data?.stream;
      if (stream == null) {
        throw const EsjCatalogFailure(EsjCatalogIssue.network);
      }
      await for (final chunk in stream) {
        if (result.length + chunk.length > maxBytes) {
          throw const EsjCatalogFailure(EsjCatalogIssue.changed);
        }
        result.add(chunk);
      }
      return result.takeBytes();
    }

    return drain().timeout(EsjClient.timeout, onTimeout: () {
      cancel.cancel();
      throw const EsjCatalogFailure(EsjCatalogIssue.timeout);
    });
  }

  EsjCatalogFailure _networkIssue(DioException error) => EsjCatalogFailure(
        switch (error.type) {
          DioExceptionType.connectionTimeout ||
          DioExceptionType.receiveTimeout ||
          DioExceptionType.sendTimeout =>
            EsjCatalogIssue.timeout,
          DioExceptionType.badCertificate => EsjCatalogIssue.certificate,
          _ when error.error is HandshakeException =>
            EsjCatalogIssue.certificate,
          _ => EsjCatalogIssue.network,
        },
      );

  /// Used only when the reader explicitly checks the detail with their ESJ
  /// session. Copy just the catalog elements, never cookie values or chapters.
  Future<EsjBookDetail> _sessionDetail(EsjBook book, CancelToken cancel) async {
    final result = Completer<EsjBookDetail>();
    void fail(EsjCatalogIssue issue) {
      if (!result.isCompleted) result.completeError(EsjCatalogFailure(issue));
    }

    final restoreLogging = EsjClient.suspendDebugLogging();
    try {
      final view = HeadlessInAppWebView(
        initialUrlRequest: EsjClient.request(book.url.path),
        initialSettings: EsjClient.settings(),
        shouldOverrideUrlLoading: (_, action) => EsjClient.navigationPolicy(
          action,
          () => fail(EsjCatalogIssue.blocked),
        ),
        shouldInterceptRequest: EsjClient.restrictMainFrame,
        onReceivedServerTrustAuthRequest: (_, challenge) =>
            EsjClient.serverTrust(
                challenge, (_) => fail(EsjCatalogIssue.certificate)),
        onReceivedError: (_, request, error) {
          if (request.isForMainFrame == true) {
            fail(EsjClient.loadError(error) == EsjProblem.certificate
                ? EsjCatalogIssue.certificate
                : EsjCatalogIssue.network);
          }
        },
        onLoadStop: (controller, url) async {
          if (result.isCompleted || url == null) return;
          if (!EsjClient.trusts(url)) {
            fail(EsjCatalogIssue.blocked);
            return;
          }
          if (url.path == EsjClient.loginPath) {
            fail(EsjCatalogIssue.signIn);
            return;
          }
          if (EsjCatalog.bookId(url) != book.id) {
            fail(EsjCatalogIssue.changed);
            return;
          }
          try {
            final Object? payload =
                await controller.evaluateJavascript(source: '''
(() => {
  if (location.origin !== '${EsjClient.origin}' ||
      location.pathname !== ${jsonEncode(book.url.path)}) return null;
  if (document.querySelector('#challenge-form, script[src^="/cdn-cgi/challenge-platform/"]')) return 'challenge';
  if (document.querySelector('form.login-box')) return 'login';
  const heading = document.querySelector('.book-detail h2')?.outerHTML;
  if (!heading) return null;
  const take = s => document.querySelector(s)?.outerHTML || '';
  const tags = Array.from(document.querySelectorAll('.offcanvas-wrapper section.widget-tags')).map(e => e.outerHTML).join('');
  return '<div class="book-detail">' + heading + '</div>' + take('ul.book-detail') +
    '<div id="details">' + take('#details .description') + '</div>' + take('#chapterList') +
    '<div class="product-gallery">' + take('.product-gallery img') + '</div>' +
    '<div class="offcanvas-wrapper">' + tags + '</div>';
})()
''');
            if (result.isCompleted) return;
            if (payload == 'challenge') {
              fail(EsjCatalogIssue.challenge);
            } else if (payload == 'login') {
              fail(EsjCatalogIssue.signIn);
            } else if (payload is String && payload.length <= 2 * 1024 * 1024) {
              result.complete(EsjCatalog.parseDetail(url, book, payload));
            } else {
              fail(EsjCatalogIssue.changed);
            }
          } on EsjCatalogFailure catch (error) {
            fail(error.issue);
          } catch (_) {
            fail(EsjCatalogIssue.changed);
          }
        },
      );

      final timer =
          Timer(EsjClient.timeout, () => fail(EsjCatalogIssue.timeout));
      unawaited(cancel.whenCancel.then((_) => fail(EsjCatalogIssue.network)));
      final started = view.run().then((_) => true, onError: (Object _) {
        fail(EsjCatalogIssue.network);
        return false;
      });
      try {
        return await result.future;
      } finally {
        timer.cancel();
        final dispose = started.then((running) async {
          if (running) await view.dispose();
        }).catchError((Object _) {});
        await dispose.timeout(const Duration(seconds: 2), onTimeout: () {});
      }
    } finally {
      restoreLogging();
    }
  }
}
