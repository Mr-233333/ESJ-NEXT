import 'dart:async';

import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/service/esj/catalog.dart';
import 'package:anx_reader/service/esj/catalog_client.dart';
import 'package:anx_reader/ui/pages/esj_account.dart';
import 'package:anx_reader/ui/pages/start.dart' show EsjEmpty;
import 'package:anx_reader/ui/theme.dart';
import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class EsjCover extends ConsumerWidget {
  const EsjCover(this.book, {super.key, required this.width});

  final EsjBook book;
  final double width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = book.cover;
    final bytes =
        url == null ? null : ref.watch(esjCoverProvider(url)).valueOrNull;
    final placeholder = ColoredBox(
      color: EsjTheme.accent(context).withValues(alpha: .12),
      child: Center(
        child: Icon(CupertinoIcons.book,
            size: width * .30, color: EsjTheme.accent(context)),
      ),
    );
    final decodeWidth =
        (MediaQuery.devicePixelRatioOf(context) * width).round();
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(width > 80 ? 9 : 5),
        child: SizedBox(
          width: width,
          height: width * 1.48,
          child: bytes == null
              ? placeholder
              : ColoredBox(
                  color: EsjTheme.surface(context),
                  child: Image.memory(
                    bytes,
                    cacheWidth: decodeWidth,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => placeholder,
                  ),
                ),
        ),
      ),
    );
  }
}

class EsjCatalogRow extends StatelessWidget {
  const EsjCatalogRow(
    this.book, {
    super.key,
    required this.onTap,
    this.onlineLabel,
  });

  final EsjBook book;
  final VoidCallback onTap;
  final String? onlineLabel;

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(vertical: 8),
      onPressed: onTap,
      child: Row(
        children: [
          EsjCover(book, width: 48),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  book.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: EsjTheme.label(context),
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                for (final line
                    in [book.author, onlineLabel].whereType<String>())
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      line,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: EsjTheme.secondary(context), fontSize: 13),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Icon(CupertinoIcons.chevron_forward,
              size: 14, color: EsjTheme.secondary(context)),
        ],
      ),
    );
  }
}

String esjIssueMessage(L10n l, Object? error) => switch (error) {
      EsjCatalogFailure(:final issue) => switch (issue) {
          EsjCatalogIssue.network => l.esjAccountNetwork,
          EsjCatalogIssue.timeout => l.esjAccountTimeout,
          EsjCatalogIssue.certificate => l.esjAccountCertificate,
          EsjCatalogIssue.blocked => l.esjSourceUnavailable,
          EsjCatalogIssue.challenge => l.esjAccountChallenge,
          EsjCatalogIssue.signIn => l.esjCatalogSignInRequired,
          EsjCatalogIssue.missing => l.esjSourceUnavailable,
          EsjCatalogIssue.changed => l.esjCatalogChanged,
        },
      _ => l.esjAccountNetwork,
    };

class EsjCatalogError extends StatelessWidget {
  const EsjCatalogError(this.error, {super.key, required this.retry});
  final Object? error;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final signIn = error is EsjCatalogFailure &&
        (error as EsjCatalogFailure).issue == EsjCatalogIssue.signIn;
    return Column(
      children: [
        EsjEmpty(
          icon: CupertinoIcons.exclamationmark_circle,
          title: esjIssueMessage(l, error),
          action: l.commonRetry,
          onTap: retry,
        ),
        if (signIn)
          CupertinoButton(
            onPressed: () => openEsjAccount(context),
            child: Text(l.esjAccountSignIn),
          ),
      ],
    );
  }
}

class EsjListContent extends ConsumerStatefulWidget {
  const EsjListContent({
    super.key,
    required this.url,
    required this.onOpen,
  });
  final Uri url;
  final ValueChanged<EsjBook> onOpen;

  @override
  ConsumerState<EsjListContent> createState() => EsjListContentState();
}

class EsjListContentState extends ConsumerState<EsjListContent> {
  final _pages = <EsjListing>[];
  final _visited = <Uri>{};
  CancelToken? _pageRequest;
  Object? _error;

  @override
  void dispose() {
    _pageRequest?.cancel();
    super.dispose();
  }

  void refresh() {
    _pageRequest?.cancel();
    setState(() {
      _pageRequest = null;
      _pages.clear();
      _visited.clear();
      _error = null;
    });
    ref.read(esjCatalogClientProvider).forget(widget.url);
    ref.invalidate(esjListingProvider(widget.url));
  }

  Future<void> _more(Uri target) async {
    if (_pageRequest != null || _visited.contains(target)) return;
    final request = CancelToken();
    setState(() {
      _pageRequest = request;
      _error = null;
    });
    try {
      final next =
          await ref.read(esjCatalogClientProvider).list(target, request);
      if (!mounted || !identical(request, _pageRequest)) return;
      setState(() {
        _pages.add(next);
        _visited.add(target);
        _pageRequest = null;
      });
    } catch (error) {
      if (!mounted || !identical(request, _pageRequest)) return;
      setState(() {
        _error = error;
        _pageRequest = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final result = ref.watch(esjListingProvider(widget.url));
    return result.when(
      loading: () => const SliverToBoxAdapter(
        child: Center(child: CupertinoActivityIndicator()),
      ),
      error: (error, _) => SliverToBoxAdapter(
        child: EsjCatalogError(error, retry: refresh),
      ),
      data: (first) {
        final books = {
          for (final page in [first, ..._pages])
            for (final book in page.books) book.id: book,
        }.values.toList();
        if (books.isEmpty) {
          return SliverToBoxAdapter(
              child: EsjEmpty(
            icon: CupertinoIcons.search,
            title: l.esjCatalogNoResults,
          ));
        }
        final next = (_pages.lastOrNull ?? first).next;
        return SliverMainAxisGroup(slivers: [
          SliverList.builder(
            itemCount: books.length,
            itemBuilder: (context, index) {
              final book = books[index];
              return EsjCatalogRow(book, onTap: () => widget.onOpen(book));
            },
          ),
          if (next != null && next != widget.url && !_visited.contains(next))
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: _pageRequest != null
                    ? const Center(child: CupertinoActivityIndicator())
                    : _error != null
                        ? EsjCatalogError(_error,
                            retry: () => unawaited(_more(next)))
                        : CupertinoButton(
                            onPressed: () => _more(next),
                            child: Text(l.esjLoadMore),
                          ),
              ),
            ),
        ]);
      },
    );
  }
}
