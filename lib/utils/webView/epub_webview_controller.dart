import 'dart:async';

typedef EpubJavaScriptHandler = FutureOr<dynamic> Function(List<dynamic> args);

class EpubJavaScriptResult {
  const EpubJavaScriptResult({this.value, this.error});

  final dynamic value;
  final String? error;
}

/// Shared controller for the EPUB reader WebView.
abstract class EpubWebViewController {
  /// Run [source] and return its completion value.
  Future<dynamic> evaluate(String source);

  /// Run [source] without using a return value.
  Future<void> execute(String source);

  Future<EpubJavaScriptResult> callAsyncJavaScript({
    required String functionBody,
  });

  void addJavaScriptHandler({
    required String handlerName,
    required EpubJavaScriptHandler callback,
  });
}
