import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/service/esj/catalog.dart';
import 'package:anx_reader/service/esj/catalog_client.dart';
import 'package:anx_reader/service/esj/library.dart';
import 'package:anx_reader/service/esj/session.dart';
import 'package:anx_reader/ui/pages/esj/catalog_widgets.dart';
import 'package:anx_reader/ui/pages/esj/store.dart';
import 'package:anx_reader/ui/pages/esj/web_reader.dart';
import 'package:anx_reader/ui/pages/start.dart' show SectionTitle;
import 'package:anx_reader/ui/scroll.dart';
import 'package:anx_reader/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:url_launcher/url_launcher.dart';

void openEsjOnlineBook(BuildContext context, EsjBook book) {
  Navigator.of(context).push(CupertinoPageRoute<void>(
    builder: (_) => _BookPage(book: book),
  ));
}

class _BookPage extends ConsumerStatefulWidget {
  const _BookPage({required this.book});
  final EsjBook book;

  @override
  ConsumerState<_BookPage> createState() => _BookPageState();
}

class _BookPageState extends ConsumerState<_BookPage> {
  bool _writing = false;
  bool _saveFailed = false;
  bool _expanded = false;

  Future<void> _save(EsjBook book, bool saved) async {
    if (_writing) return;
    setState(() {
      _writing = true;
      _saveFailed = false;
    });
    try {
      final library = ref.read(esjLibraryProvider);
      if (saved) {
        final l = L10n.of(context);
        final navigator = Navigator.of(context, rootNavigator: true);
        final remove = await GlassDialog.show<bool>(
          context: context,
          title: l.esjRemoveOnline,
          message: l.esjRemoveOnlineDetail,
          actions: [
            GlassDialogAction(
              label: l.commonCancel,
              isCancel: true,
              onPressed: () => navigator.pop(false),
            ),
            GlassDialogAction(
              label: l.commonDelete,
              isDestructive: true,
              onPressed: () => navigator.pop(true),
            ),
          ],
        );
        if (!mounted || remove != true) return;
        await library.remove(book.id);
      } else {
        await library.add(book);
      }
      if (mounted) ref.invalidate(esjSavedBooksProvider);
    } catch (_) {
      if (mounted) setState(() => _saveFailed = true);
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  void _openContents(EsjBook book) {
    Navigator.of(context).push(CupertinoPageRoute<void>(
      builder: (context) => Consumer(builder: (context, ref, _) {
        final l = L10n.of(context);
        final provider = esjDetailProvider(widget.book);
        return EsjDetailPage(
          title: l.esjCatalogContents,
          sliver: ref.watch(provider).when(
                skipLoadingOnRefresh: false,
                loading: () => const SliverToBoxAdapter(
                  child: Center(child: CupertinoActivityIndicator()),
                ),
                data: (detail) => detail.contents.isNotEmpty
                    ? _Contents(book: detail.book, items: detail.contents)
                    : SliverToBoxAdapter(
                        child: _SourceFallback(book: detail.book)),
                error: (error, _) => SliverToBoxAdapter(
                  child: Column(children: [
                    EsjCatalogError(error,
                        retry: () => ref.invalidate(provider)),
                    _SourceFallback(book: book),
                  ]),
                ),
              ),
        );
      }),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final provider = esjDetailProvider(widget.book);
    final response = ref.watch(provider);
    ref.listen(provider, (_, result) {
      if (result case AsyncData(:final value)) {
        ref.read(esjDetailCoversProvider.notifier).remember(value.book);
      }
    });
    final detail = response.asData?.value;
    void refresh() {
      ref.read(esjSessionProvider.notifier).retryCatalog();
      ref.invalidate(esjCoverProvider);
      ref.invalidate(provider);
    }

    final book = detail?.book ?? widget.book;
    final bookList = ref.watch(esjSavedBooksProvider);
    final saved =
        bookList.valueOrNull?.any((entry) => entry.id == book.id) ?? false;
    return EsjDetailPage(
      title: book.title,
      actions: [
        GlassBarItem.icon(
          icon: const Icon(CupertinoIcons.arrow_clockwise),
          label: l.commonRefresh,
          enabled: !response.isLoading,
          onTap: refresh,
        ),
      ],
      sliver: SliverMainAxisGroup(slivers: [
        SliverToBoxAdapter(
            child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _BookHeader(book: book, detail: detail),
            const SizedBox(height: 14),
            Row(textDirection: TextDirection.ltr, children: [
              Expanded(
                child: EsjCatalogAction(
                  label: l.esjReadOnline,
                  primary: true,
                  enabled: !response.isLoading,
                  onTap: () => _openContents(book),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Semantics(
                  selected: saved,
                  child: EsjCatalogAction(
                    label: saved ? l.esjAlreadySavedOnline : l.esjSaveOnline,
                    enabled: !_writing && !bookList.isLoading,
                    onTap: () => _save(book, saved),
                  ),
                ),
              ),
            ]),
            if (_saveFailed || bookList.hasError)
              Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(l.esjOnlineSaveFailed)),
            if (response.isLoading)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CupertinoActivityIndicator()),
              ),
            if (!response.isLoading && response.hasError)
              EsjCatalogError(response.error, retry: refresh),
            if (detail?.tags.isNotEmpty == true) ...[
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final tag in detail!.tags) EsjTagChip(tag),
              ]),
            ],
            if (detail?.synopsis case final synopsis?
                when synopsis.isNotEmpty) ...[
              const SizedBox(height: 20),
              SectionTitle(l.esjCatalogSynopsis),
              const SizedBox(height: 6),
              Text(synopsis,
                  maxLines: !_expanded && synopsis.length > 100 ? 5 : null,
                  overflow: !_expanded && synopsis.length > 100
                      ? TextOverflow.ellipsis
                      : null,
                  style: TextStyle(
                      fontSize: 16,
                      height: 1.55,
                      color: EsjTheme.label(context))),
              if (synopsis.length > 100)
                CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: () => setState(() => _expanded = !_expanded),
                  child: Text(_expanded ? l.esjCollapse : l.esjExpand),
                ),
            ],
            const SizedBox(height: 16),
            SectionTitle(l.esjCatalogContents),
          ],
        )),
        if (detail?.contents.isNotEmpty == true)
          _Contents(book: book, items: detail!.contents)
        else if (!response.isLoading)
          SliverToBoxAdapter(child: _SourceFallback(book: book)),
      ]),
    );
  }
}

class _BookHeader extends StatelessWidget {
  const _BookHeader({required this.book, required this.detail});
  final EsjBook book;
  final EsjBookDetail? detail;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final values = [
      book.author,
      detail?.category,
      detail?.status,
      if (detail?.updated case final update?) '${l.esjNew} · $update',
    ].whereType<String>();
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          EsjCover(book, width: 112),
          if (values.isNotEmpty) ...[
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final value in values)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(value,
                          style: TextStyle(
                            color: EsjTheme.secondary(context),
                            fontSize: 14,
                            height: 1.32,
                          )),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SourceFallback extends StatelessWidget {
  const _SourceFallback({required this.book});
  final EsjBook book;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l.esjCatalogContentsUnavailable,
            style: TextStyle(color: EsjTheme.secondary(context))),
        CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => openEsjSource(context, book, book.url),
          child: Text(l.esjOpenOfficial),
        ),
      ]),
    );
  }
}

class _Contents extends StatefulWidget {
  const _Contents({required this.book, required this.items});
  final EsjBook book;
  final List<EsjContentsItem> items;

  @override
  State<_Contents> createState() => _ContentsState();
}

class _ContentsState extends State<_Contents> {
  final _closed = <EsjVolume>{};

  void _append(List<EsjContentsItem> items, int depth,
      List<(EsjContentsItem, int)> result) {
    for (final item in items) {
      result.add((item, depth));
      if (item is EsjVolume && !_closed.contains(item)) {
        _append(item.items, depth + 1, result);
      }
    }
  }

  Future<void> _open(EsjChapter chapter) async {
    if (!chapter.external) {
      openEsjSource(context, widget.book, chapter.url);
      return;
    }
    final l = L10n.of(context);
    final navigator = Navigator.of(context, rootNavigator: true);
    final allowed = await GlassDialog.show<bool>(
      context: context,
      title: l.esjExternalChapter,
      message: chapter.url.host,
      actions: [
        GlassDialogAction(
          label: l.commonCancel,
          isCancel: true,
          onPressed: () => navigator.pop(false),
        ),
        GlassDialogAction(
          label: l.commonOk,
          isPrimary: true,
          onPressed: () => navigator.pop(true),
        ),
      ],
    );
    if (allowed != true || !mounted) return;
    try {
      if (await launchUrl(chapter.url, mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {
      // Leave the catalog in place when an external browser is unavailable.
    }
    if (!mounted) return;
    await GlassDialog.show<void>(
      context: context,
      title: l.commonFailed,
      actions: [
        GlassDialogAction(
          label: l.commonOk,
          isPrimary: true,
          onPressed: () => navigator.pop(),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final rows = <(EsjContentsItem, int)>[];
    _append(widget.items, 0, rows);
    return SliverList.builder(
      itemCount: rows.length,
      itemBuilder: (context, index) {
        final (entry, depth) = rows[index];
        final inset = (depth * 15.0).clamp(0.0, 55.0);
        final label = Text(entry.title,
            style: TextStyle(
              color: entry is EsjContentsNote
                  ? EsjTheme.secondary(context)
                  : EsjTheme.label(context),
              fontSize: entry is EsjChapter ? 15 : 14,
              fontWeight:
                  entry is EsjVolume ? FontWeight.w700 : FontWeight.normal,
            ));
        return Padding(
          padding: EdgeInsetsDirectional.only(start: inset),
          child: switch (entry) {
            EsjContentsNote() => Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: label,
              ),
            EsjVolume() => Semantics(
                expanded: !_closed.contains(entry),
                child: CupertinoButton(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
                  onPressed: () => setState(() {
                    if (!_closed.add(entry)) _closed.remove(entry);
                  }),
                  child: Row(children: [
                    Icon(
                        _closed.contains(entry)
                            ? CupertinoIcons.chevron_forward
                            : CupertinoIcons.chevron_down,
                        size: 13,
                        color: EsjTheme.accent(context)),
                    const SizedBox(width: 7),
                    Expanded(child: label),
                  ]),
                ),
              ),
            EsjChapter() => CupertinoButton(
                alignment: AlignmentDirectional.centerStart,
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 9),
                onPressed: () => _open(entry),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      label,
                      if (entry.external || entry.extra)
                        Text(
                            entry.external
                                ? l.esjExternalChapter
                                : l.esjSupplement,
                            style: TextStyle(
                                fontSize: 12,
                                color: EsjTheme.secondary(context))),
                    ]),
              ),
          },
        );
      },
    );
  }
}
