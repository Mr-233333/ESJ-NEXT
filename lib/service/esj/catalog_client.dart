import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:anx_reader/service/esj/catalog.dart';
import 'package:anx_reader/service/esj/catalog_web.dart';
import 'package:anx_reader/service/esj/session.dart';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final esjCatalogClientProvider = Provider<EsjCatalogClient>((ref) {
  final client = EsjCatalogClient(
      onSessionLost: () {
        ref.read(esjSessionProvider.notifier).catalogExpired();
      },
      hasProfile: () => ref.read(esjSessionProvider).profile != null);
  ref.listen(esjCatalogRevisionProvider, (_, __) => client.resetAudience());
  ref.onDispose(client.close);
  return client;
});

final esjListingProvider = FutureProvider.autoDispose.family<EsjListing, Uri>(
  (ref, uri) {
    ref.watch(esjCatalogRevisionProvider);
    if (ref.watch(esjCatalogPausedProvider)) {
      throw const EsjCatalogFailure(EsjCatalogIssue.signIn);
    }
    final token = CancelToken();
    ref.onDispose(token.cancel);
    return ref.watch(esjCatalogClientProvider).list(uri, token);
  },
);

final esjDetailProvider =
    FutureProvider.autoDispose.family<EsjBookDetail, EsjBook>((ref, book) {
  ref.watch(esjCatalogRevisionProvider);
  if (ref.watch(esjCatalogPausedProvider)) {
    throw const EsjCatalogFailure(EsjCatalogIssue.signIn);
  }
  final token = CancelToken();
  ref.onDispose(token.cancel);
  return ref.watch(esjCatalogClientProvider).detail(book, token);
});

final esjCoverProvider = FutureProvider.autoDispose.family<Uint8List, Uri>(
  (ref, uri) {
    final token = CancelToken();
    ref.onDispose(token.cancel);
    return ref.watch(esjCatalogClientProvider).cover(uri, token);
  },
);

final esjDetailCoversProvider =
    NotifierProvider<EsjDetailCovers, Map<String, Uri>>(EsjDetailCovers.new);

class EsjDetailCovers extends Notifier<Map<String, Uri>> {
  @override
  Map<String, Uri> build() {
    ref.watch(esjCatalogRevisionProvider);
    return const {};
  }

  void remember(EsjBook book) {
    final url = book.cover;
    if (url == null || state[book.id] == url) return;
    final updated = {...state}..remove(book.id);
    updated[book.id] = url;
    if (updated.length > 80) updated.remove(updated.keys.first);
    state = updated;
  }
}

// Covers use system TLS trust even when private WebDAV enables custom trust.
class _StrictHttpOverrides extends HttpOverrides {}

class EsjCatalogClient {
  EsjCatalogClient({
    required this.onSessionLost,
    required this.hasProfile,
  }) {
    _http.httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () => _StrictHttpOverrides().createHttpClient(null)
        ..findProxy = ((_) => 'DIRECT')
        ..maxConnectionsPerHost = 3
        ..connectionFactory = _connectCover,
    );
  }

  final void Function() onSessionLost;
  final bool Function() hasProfile;
  final _http = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 18),
    responseType: ResponseType.stream,
    followRedirects: false,
    validateStatus: (_) => true,
  ));
  final _covers = <Uri, Uint8List>{};
  final _unavailable = <Uri, ({DateTime until, EsjCatalogIssue issue})>{};
  int _coverSize = 0;
  Future<void> _metadataTail = Future.value();
  bool _sawMember = false;

  void close() => _http.close(force: true);

  void resetAudience() => _sawMember = false;

  Future<EsjListing> list(Uri url, CancelToken cancel) {
    if (!EsjCatalog.isListing(url)) {
      throw const EsjCatalogFailure(EsjCatalogIssue.blocked);
    }
    return _metadata(url, cancel, (page) {
      return EsjCatalog.parseListing(page.url, page.html);
    });
  }

  Future<EsjBookDetail> detail(EsjBook book, CancelToken cancel) {
    if (EsjCatalog.bookId(book.url) != book.id) {
      throw const EsjCatalogFailure(EsjCatalogIssue.blocked);
    }
    return _metadata(book.url, cancel, (page) {
      return EsjCatalog.parseDetail(page.url, book, page.html);
    });
  }

  Future<T> _metadata<T>(
    Uri url,
    CancelToken cancel,
    T Function(CatalogPage) parse,
  ) {
    // One native metadata view at a time. Canceled queued requests never mount.
    final job = _metadataTail.then((_) async {
      if (cancel.isCancelled) throw cancel.cancelError!;
      try {
        final page = await visitCatalog(url, cancel);
        if (cancel.isCancelled) throw cancel.cancelError!;
        if (page.signedIn == false && (_sawMember || hasProfile())) {
          throw const EsjCatalogFailure(EsjCatalogIssue.signIn);
        }
        final data = parse(page);
        _sawMember |= page.signedIn == true;
        return data;
      } on EsjCatalogFailure catch (error) {
        if (!cancel.isCancelled &&
            error.issue == EsjCatalogIssue.signIn &&
            (_sawMember || hasProfile())) {
          _sawMember = false;
          onSessionLost();
        }
        rethrow;
      }
    });
    _metadataTail =
        job.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return Future.any([
      job,
      cancel.whenCancel.then<T>((error) => throw error),
    ]);
  }

  Future<Uint8List> cover(Uri uri, CancelToken cancel) async {
    if (!EsjCatalog.isCover(uri)) {
      throw const EsjCatalogFailure(EsjCatalogIssue.blocked);
    }
    final now = DateTime.now();
    final unavailable = _unavailable[uri];
    if (unavailable != null && now.isBefore(unavailable.until)) {
      throw EsjCatalogFailure(unavailable.issue);
    }
    final existing = _covers.remove(uri);
    if (existing != null) {
      _covers[uri] = existing;
      return existing;
    }
    try {
      final data = await _downloadCover(uri, cancel).timeout(
        const Duration(seconds: 24),
        onTimeout: () {
          cancel.cancel();
          throw const EsjCatalogFailure(EsjCatalogIssue.timeout);
        },
      );
      while (_covers.isNotEmpty &&
          (_covers.length >= 40 ||
              _coverSize + data.length > 12 * 1024 * 1024)) {
        _coverSize -= _covers.remove(_covers.keys.first)!.length;
      }
      _coverSize -= _covers.remove(uri)?.length ?? 0;
      _covers[uri] = data;
      _coverSize += data.length;
      return data;
    } on EsjCatalogFailure catch (error) {
      if (error.issue == EsjCatalogIssue.missing ||
          error.issue == EsjCatalogIssue.restricted) {
        _unavailable.remove(uri);
        _unavailable[uri] = (
          until: DateTime.now().add(const Duration(minutes: 3)),
          issue: error.issue,
        );
        if (_unavailable.length > 120) {
          _unavailable.remove(_unavailable.keys.first);
        }
      }
      rethrow;
    } on DioException catch (error) {
      throw EsjCatalogFailure(switch (error.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.receiveTimeout ||
        DioExceptionType.sendTimeout =>
          EsjCatalogIssue.timeout,
        DioExceptionType.badCertificate => EsjCatalogIssue.certificate,
        _ when error.error is HandshakeException => EsjCatalogIssue.certificate,
        _ => EsjCatalogIssue.network,
      });
    }
  }

  Future<Uint8List> _downloadCover(Uri url, CancelToken cancel) async {
    const maxBytes = 6 * 1024 * 1024;
    for (var redirects = 0; redirects <= 3; redirects++) {
      final response = await _http.getUri<ResponseBody>(
        url,
        cancelToken: cancel,
        options: Options(headers: const {HttpHeaders.acceptHeader: 'image/*'}),
      );
      final status = response.statusCode ?? 0;
      if (const {301, 302, 303, 307, 308}.contains(status)) {
        final location = response.headers.value(HttpHeaders.locationHeader);
        await _discard(response);
        final next = EsjCatalog.coverAddress(url, location);
        if (next == null || next == url || redirects == 3) {
          throw const EsjCatalogFailure(EsjCatalogIssue.blocked);
        }
        url = next;
        continue;
      }

      final type = response.headers
          .value(Headers.contentTypeHeader)
          ?.split(';')
          .first
          .trim()
          .toLowerCase();
      final length = int.tryParse(
          response.headers.value(Headers.contentLengthHeader) ?? '');
      final stream = response.data?.stream;
      if (status != 200 ||
          type == null ||
          (!type.startsWith('image/') && type != 'application/octet-stream') ||
          type == 'image/svg+xml' ||
          (length != null && length > maxBytes) ||
          stream == null) {
        await _discard(response);
        throw EsjCatalogFailure(switch (status) {
          401 || 403 || 429 || 451 => EsjCatalogIssue.restricted,
          >= 500 => EsjCatalogIssue.network,
          _ => EsjCatalogIssue.missing,
        });
      }

      final bytes = BytesBuilder(copy: false);
      await for (final chunk in stream) {
        if (bytes.length + chunk.length > maxBytes) {
          throw const EsjCatalogFailure(EsjCatalogIssue.missing);
        }
        bytes.add(chunk);
      }
      final data = bytes.takeBytes();
      if (!_looksLikeImage(data) || !await _validDimensions(data)) {
        throw const EsjCatalogFailure(EsjCatalogIssue.missing);
      }
      return data;
    }
    throw const EsjCatalogFailure(EsjCatalogIssue.blocked);
  }

  Future<void> _discard(Response<ResponseBody> response) async {
    await response.data?.stream.listen((_) {}).cancel();
  }

  static bool _looksLikeImage(Uint8List bytes) {
    if (bytes.length < 16) return false;
    bool marker(int at, String signature) =>
        String.fromCharCodes(bytes.getRange(at, at + signature.length)) ==
        signature;
    return marker(0, 'GIF87a') ||
        marker(0, 'GIF89a') ||
        marker(0, '\x89PNG\r\n\x1a\n') ||
        (bytes[0] == 0xff && bytes[1] == 0xd8 && bytes[2] == 0xff) ||
        (marker(0, 'RIFF') && marker(8, 'WEBP')) ||
        (marker(4, 'ftyp') && (marker(8, 'avif') || marker(8, 'avis'))) ||
        marker(0, 'BM') ||
        marker(0, '\x00\x00\x01\x00');
  }

  static Future<bool> _validDimensions(Uint8List data) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(data);
    try {
      final image = await ui.ImageDescriptor.encoded(buffer);
      try {
        return image.width * image.height <= 40 * 1000 * 1000 &&
            image.width <= image.height * 6 &&
            image.height <= image.width * 6;
      } finally {
        image.dispose();
      }
    } catch (_) {
      return false;
    } finally {
      buffer.dispose();
    }
  }

  static Future<ConnectionTask<Socket>> _connectCover(
    Uri uri,
    String? proxyHost,
    int? proxyPort,
  ) async {
    if (proxyHost != null || !EsjCatalog.isCover(uri)) {
      throw const SocketException('Disallowed cover target');
    }
    final addresses =
        (await InternetAddress.lookup(uri.host)).where(_isPublicAddress);
    // Dart retains the lookup hostname for TLS when dialing this address.
    final address = addresses
            .where((ip) => ip.type == InternetAddressType.IPv4)
            .firstOrNull ??
        addresses.firstOrNull;
    if (address == null || address.host != uri.host) {
      throw const SocketException('Disallowed cover target');
    }
    return SecureSocket.startConnect(address, uri.port);
  }

  static bool _isPublicAddress(InternetAddress address) {
    final b = address.rawAddress;
    if (address.type == InternetAddressType.IPv6) {
      // Global unicast, excluding protocol assignments, documentation and 6to4.
      return (b[0] & 0xe0) == 0x20 &&
          !(b[0] == 0x20 &&
              b[1] == 0x01 &&
              (b[2] < 2 || (b[2] == 0x0d && b[3] == 0xb8))) &&
          !(b[0] == 0x20 && b[1] == 0x02) &&
          !(b[0] == 0x3f && b[1] == 0xff && b[2] < 0x10);
    }
    return b[0] != 0 &&
        b[0] != 10 &&
        b[0] != 127 &&
        b[0] < 224 &&
        !(b[0] == 100 && b[1] >= 64 && b[1] <= 127) &&
        !(b[0] == 169 && b[1] == 254) &&
        !(b[0] == 172 && b[1] >= 16 && b[1] <= 31) &&
        !(b[0] == 192 &&
            (b[1] == 0 || b[1] == 168 || (b[1] == 88 && b[2] == 99))) &&
        !(b[0] == 198 &&
            (b[1] == 18 || b[1] == 19 || (b[1] == 51 && b[2] == 100))) &&
        !(b[0] == 203 && b[1] == 0 && b[2] == 113);
  }
}
