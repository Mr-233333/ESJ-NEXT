import 'dart:async';
import 'dart:typed_data';

import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/service/esj/catalog.dart';
import 'package:anx_reader/service/esj/client.dart';
import 'package:anx_reader/ui/pages/esj/catalog_widgets.dart';
import 'package:anx_reader/ui/pages/esj_account.dart';
import 'package:anx_reader/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Tooltip;
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

void openEsjSource(BuildContext context, EsjBook book, Uri url) {
  if (!EsjCatalog.isChapter(url, book.id) &&
      EsjCatalog.bookId(url) != book.id) {
    return;
  }
  Navigator.of(context).push(CupertinoPageRoute<void>(
    builder: (_) => _EsjSourcePage(book: book, url: url),
  ));
}

class _EsjSourcePage extends StatefulWidget {
  const _EsjSourcePage({required this.book, required this.url});
  final EsjBook book;
  final Uri url;

  @override
  State<_EsjSourcePage> createState() => _EsjSourcePageState();
}

class _EsjSourcePageState extends State<_EsjSourcePage> {
  InAppWebViewController? _controller;
  Timer? _deadline;
  EsjCatalogIssue? _issue;
  Uri? _lastPage;
  bool _loading = true;
  int _navigation = 0;
  bool _covered = false;
  late final VoidCallback _restoreLogging;

  bool _allowed(Uri? url) =>
      EsjCatalog.isChapter(url, widget.book.id) ||
      EsjCatalog.bookId(url) == widget.book.id;

  EsjCatalogIssue _blocked(Uri? url) =>
      EsjClient.trusts(url) && url!.path == EsjClient.loginPath
          ? EsjCatalogIssue.signIn
          : EsjCatalogIssue.blocked;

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

  void _failed(EsjCatalogIssue issue, {bool cover = false}) {
    if (!mounted) return;
    _deadline?.cancel();
    setState(() {
      _issue = issue;
      _loading = false;
      if (cover) _covered = true;
    });
  }

  void _started(InAppWebViewController controller, Uri? url) {
    if (!mounted || url == null || url.toString() == 'about:blank') return;
    _navigation++;
    if (!_allowed(url)) {
      _failed(_blocked(url), cover: true);
      unawaited(controller.stopLoading().catchError((Object _) {}));
      return;
    }
    setState(() {
      _lastPage = url;
      _issue = null;
      _loading = true;
    });
    _deadline?.cancel();
    _deadline =
        Timer(EsjClient.timeout, () => _failed(EsjCatalogIssue.timeout));
  }

  Future<void> _finished(InAppWebViewController controller, Uri? url) async {
    if (!mounted || !_allowed(url)) return;
    final navigation = _navigation;
    _deadline?.cancel();
    setState(() {
      _loading = false;
      _covered = false;
    });

    try {
      final marker = await controller.evaluateJavascript(source: """
(() => {
  if (location.origin !== '${EsjClient.origin}') return null;
  if (document.querySelector('#challenge-form, script[src^="/cdn-cgi/challenge-platform/"]')) return 'challenge';
  if (document.querySelector('form.login-box')) return 'login';
  return null;
})()
""").timeout(const Duration(seconds: 2));
      if (!mounted || navigation != _navigation) return;
      if (marker == 'challenge') _failed(EsjCatalogIssue.challenge);
      if (marker == 'login') _failed(EsjCatalogIssue.signIn);
    } catch (_) {
      // Keep the genuine site page available if its marker cannot be read.
    }
  }

  Future<void> _retry() async {
    final controller = _controller;
    if (controller == null) return;
    final target = _lastPage ?? widget.url;
    setState(() => _issue = null);
    try {
      await controller.loadUrl(urlRequest: EsjClient.request(target.path));
    } catch (_) {
      _failed(EsjCatalogIssue.network);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final color = EsjTheme.background(context, grouped: true);
    return CupertinoPageScaffold(
      backgroundColor: color,
      navigationBar: CupertinoNavigationBar(
        backgroundColor: color,
        middle: const Text(EsjClient.host),
        trailing: Tooltip(
          message: l.commonRefresh,
          child: CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: _loading ? null : _retry,
            child: const Icon(CupertinoIcons.arrow_clockwise),
          ),
        ),
      ),
      child: SafeArea(
          child: Column(children: [
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(8),
            child: CupertinoActivityIndicator(),
          ),
        if (_issue case final issue?)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Semantics(
              liveRegion: true,
              child: Column(children: [
                Text(esjIssueMessage(l, EsjCatalogFailure(issue)),
                    textAlign: TextAlign.center),
                if (issue == EsjCatalogIssue.signIn)
                  CupertinoButton(
                    onPressed: () => openEsjAccount(context),
                    child: Text(l.esjAccountSignIn),
                  ),
              ]),
            ),
          ),
        Expanded(
            child: Stack(fit: StackFit.expand, children: [
          InAppWebView(
            initialUrlRequest: EsjClient.request(widget.url.path),
            initialSettings: EsjClient.settings(),
            onWebViewCreated: (controller) {
              _controller = controller;
              _started(controller, widget.url);
            },
            shouldOverrideUrlLoading: (_, action) {
              if (!action.isForMainFrame || _allowed(action.request.url)) {
                return NavigationActionPolicy.ALLOW;
              }
              _failed(_blocked(action.request.url));
              return NavigationActionPolicy.CANCEL;
            },
            shouldInterceptRequest: (_, request) async {
              if (request.isForMainFrame != true || _allowed(request.url)) {
                return null;
              }
              _failed(_blocked(request.url), cover: true);
              return WebResourceResponse(
                contentType: 'text/plain',
                statusCode: 403,
                reasonPhrase: 'Forbidden',
                data: Uint8List(0),
              );
            },
            onLoadStart: _started,
            onLoadStop: _finished,
            onReceivedError: (_, request, error) {
              if (request.isForMainFrame == true && _allowed(request.url)) {
                _failed(EsjClient.loadError(error) == EsjProblem.certificate
                    ? EsjCatalogIssue.certificate
                    : EsjCatalogIssue.network);
              }
            },
            onReceivedHttpError: (_, request, response) {
              if (request.isForMainFrame == true && _allowed(request.url)) {
                // The native page may present a normal ESJ verification step.
                if (response.statusCode == 401) {
                  _failed(EsjCatalogIssue.signIn);
                } else if (response.statusCode == 404 ||
                    response.statusCode == 410) {
                  _failed(EsjCatalogIssue.missing);
                } else {
                  _failed(EsjCatalogIssue.blocked);
                }
              }
            },
            onReceivedServerTrustAuthRequest: (_, challenge) =>
                EsjClient.serverTrust(
              challenge,
              (_) => _failed(EsjCatalogIssue.certificate),
            ),
          ),
          if (_covered) ColoredBox(color: color),
        ])),
      ])),
    );
  }
}
