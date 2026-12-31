import 'dart:async';

import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/service/esj/catalog.dart';
import 'package:anx_reader/service/esj/catalog_client.dart';
import 'package:anx_reader/service/esj/session.dart';
import 'package:anx_reader/ui/pages/esj_account.dart';
import 'package:anx_reader/ui/theme.dart';
import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

class EsjCover extends ConsumerWidget {
  const EsjCover(this.book, {super.key, required this.width});

  final EsjBook book;
  final double width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listed = book.cover;
    final fallback = ref.watch(
      esjDetailCoversProvider.select((covers) => covers[book.id]),
    );
    final original =
        listed == null ? null : ref.watch(esjCoverProvider(listed));
    final alternate = fallback != null &&
            fallback != listed &&
            (original == null || original.hasError)
        ? ref.watch(esjCoverProvider(fallback))
        : null;
    final result = alternate ?? original;
    final decodeWidth =
        (MediaQuery.devicePixelRatioOf(context) * width).round();

    Widget placeholder({required bool missing}) => ColoredBox(
          color: Color.alphaBlend(
            EsjTheme.secondary(context).withValues(alpha: .11),
            EsjTheme.surface(context),
          ),
          child: missing
              ? Center(
                  child: Icon(CupertinoIcons.book,
                      size: width * .27, color: EsjTheme.secondary(context)),
                )
              : null,
        );

    final bytes = result?.valueOrNull;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(width > 80 ? 8 : 5),
        child: SizedBox(
          width: width,
          height: width * 1.48,
          child: bytes != null
              ? ColoredBox(
                  color: EsjTheme.surface(context),
                  child: Image.memory(
                    bytes,
                    cacheWidth: decodeWidth,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => placeholder(missing: true),
                  ),
                )
              : placeholder(missing: result?.isLoading != true),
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
          EsjCatalogIssue.restricted => l.esjCatalogRestricted,
          EsjCatalogIssue.signIn => l.esjCatalogSignInRequired,
          EsjCatalogIssue.missing => l.esjCatalogMissing,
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: EsjTheme.surface(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: EsjTheme.secondary(context).withValues(alpha: .18),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(esjIssueMessage(l, error),
                  style: TextStyle(color: EsjTheme.secondary(context))),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (signIn)
                    EsjCatalogAction(
                      label: l.esjAccountSignIn,
                      onTap: () => openEsjAccount(context),
                      primary: true,
                    ),
                  EsjCatalogAction(label: l.commonRetry, onTap: retry),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class EsjCatalogAction extends StatelessWidget {
  const EsjCatalogAction({
    super.key,
    required this.label,
    required this.onTap,
    this.primary = false,
    this.enabled = true,
  });

  final String label;
  final VoidCallback onTap;
  final bool primary, enabled;

  @override
  Widget build(BuildContext context) => GlassButton.custom(
        label: label,
        onTap: onTap,
        enabled: enabled,
        surfaceStyle: GlassSurfaceStyle.solid,
        shape: const LiquidRoundedSuperellipse(borderRadius: 13),
        color: primary ? EsjTheme.accent(context) : EsjTheme.surface(context),
        stretch: 0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: primary
                        ? CupertinoTheme.of(context).primaryContrastingColor
                        : EsjTheme.label(context),
                  )),
            ),
          ),
        ),
      );
}

class EsjListContent extends ConsumerStatefulWidget {
  const EsjListContent({
    super.key,
    required this.url,
    required this.onOpen,
    this.layout,
  });
  final Uri url;
  final ValueChanged<EsjBook> onOpen;
  final Widget Function(List<EsjBook> books)? layout;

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

  void _clearPages() {
    _pageRequest?.cancel();
    _pageRequest = null;
    _pages.clear();
    _visited.clear();
    _error = null;
  }

  Future<void> refresh() async {
    setState(_clearPages);
    ref.read(esjSessionProvider.notifier).retryCatalog();
    ref.invalidate(esjCoverProvider);
    try {
      final provider = esjListingProvider(widget.url);
      ref.invalidate(provider);
      await ref.read(provider.future);
    } catch (_) {
      // The provider presents a typed failure in the list.
    }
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
    ref.listen(esjCatalogRevisionProvider, (_, __) => _clearPages());
    final result = ref.watch(esjListingProvider(widget.url));
    return result.when(
      skipLoadingOnRefresh: false,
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
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(l.esjCatalogNoResults,
                  style: TextStyle(color: EsjTheme.secondary(context))),
            ),
          );
        }
        final next = (_pages.lastOrNull ?? first).next;
        return SliverMainAxisGroup(slivers: [
          widget.layout?.call(books) ??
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
                        : Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: EsjCatalogAction(
                              label: l.esjLoadMore,
                              onTap: () => unawaited(_more(next)),
                            ),
                          ),
              ),
            ),
        ]);
      },
    );
  }
}
