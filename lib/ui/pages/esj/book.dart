import 'dart:async';
import 'dart:ui' as ui;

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
import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:url_launcher/url_launcher.dart';

void openEsjOnlineBook(BuildContext context, EsjBook book) {
  Navigator.of(context).push(CupertinoPageRoute<void>(
    builder: (_) => _BookPage(book: book),
  ));
}

final _coverTint =
    FutureProvider.autoDispose.family<Color?, Uri>((ref, url) async {
  final bytes = await ref.watch(esjCoverProvider(url).future);
  final codec =
      await ui.instantiateImageCodec(bytes, targetWidth: 1, targetHeight: 1);
  try {
    final frame = await codec.getNextFrame();
    try {
      final pixels = await frame.image.toByteData();
      if (pixels == null ||
          pixels.lengthInBytes < 4 ||
          pixels.getUint8(3) < 100) {
        return null;
      }
      return Color.fromARGB(
          255, pixels.getUint8(0), pixels.getUint8(1), pixels.getUint8(2));
    } finally {
      frame.image.dispose();
    }
  } finally {
    codec.dispose();
  }
});

class _BookPage extends ConsumerStatefulWidget {
  const _BookPage({required this.book});
  final EsjBook book;

  @override
  ConsumerState<_BookPage> createState() => _BookPageState();
}

class _BookPageState extends ConsumerState<_BookPage> {
  EsjBookDetail? _detail;
  Object? _error;
  CancelToken? _request;
  bool _writing = false;
  bool _saveFailed = false;
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _request?.cancel();
    super.dispose();
  }

  Future<void> _refresh({bool useSession = false}) async {
    if (_request != null) return;
    final token = CancelToken();
    setState(() {
      _error = null;
      _request = token;
    });
    try {
      final detail = await ref.read(esjCatalogClientProvider).detail(
            widget.book,
            token,
            useSession: useSession,
          );
      if (mounted) setState(() => _detail = detail);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _request = null);
    }
  }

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
        final remove = await showCupertinoDialog<bool>(
          context: context,
          builder: (context) => CupertinoAlertDialog(
            title: Text(l.esjRemoveOnline),
            content: Text(l.esjRemoveOnlineDetail),
            actions: [
              CupertinoDialogAction(
                onPressed: () => Navigator.pop(context, false),
                child: Text(l.commonCancel),
              ),
              CupertinoDialogAction(
                isDestructiveAction: true,
                onPressed: () => Navigator.pop(context, true),
                child: Text(l.commonDelete),
              ),
            ],
          ),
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
      builder: (context) => EsjDetailPage(
        title: L10n.of(context).esjCatalogContents,
        sliver: _detail?.contents.isNotEmpty == true
            ? _Contents(book: book, items: _detail!.contents)
            : SliverToBoxAdapter(child: _SourceFallback(book: book)),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final detail = _detail;
    final book = detail?.book ?? widget.book;
    final bookList = ref.watch(esjSavedBooksProvider);
    final saved =
        bookList.valueOrNull?.any((entry) => entry.id == book.id) ?? false;
    final needsSession = _error is EsjCatalogFailure &&
        (_error as EsjCatalogFailure).issue == EsjCatalogIssue.signIn;
    final verifiedSession = ref.watch(esjSessionProvider.select(
      (state) => state.status == EsjSessionStatus.signedIn,
    ));

    final withSession = needsSession ||
        (verifiedSession && (detail?.contents.isEmpty ?? false));

    return EsjDetailPage(
      title: book.title,
      actions: [
        GlassBarItem.icon(
          icon: const Icon(CupertinoIcons.arrow_clockwise),
          label: l.commonRefresh,
          enabled: _request == null,
          onTap: () => _refresh(useSession: withSession),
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
                  child: CupertinoButton(
                minimumSize: const Size(44, 50),
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
                color: EsjTheme.accent(context),
                onPressed: _request != null && detail == null
                    ? null
                    : () => _openContents(book),
                child: Text(l.esjReadOnline,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: EsjTheme.dark(context)
                            ? CupertinoColors.black
                            : CupertinoColors.white)),
              )),
              const SizedBox(width: 10),
              Expanded(
                  child: CupertinoButton(
                minimumSize: const Size(44, 50),
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
                color: EsjTheme.surface(context),
                onPressed: _writing || bookList.isLoading
                    ? null
                    : () => _save(book, saved),
                child: Text(saved ? l.esjAlreadySavedOnline : l.esjSaveOnline,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: EsjTheme.accent(context),
                        fontWeight: FontWeight.w600)),
              )),
            ]),
            if (_saveFailed || bookList.hasError)
              Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(l.esjOnlineSaveFailed)),
            if (_request != null)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CupertinoActivityIndicator()),
              ),
            if (_error != null)
              EsjCatalogError(
                _error,
                retry: () => _refresh(useSession: withSession),
              ),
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
        else if (_request == null)
          SliverToBoxAdapter(child: _SourceFallback(book: book)),
      ]),
    );
  }
}

class _BookHeader extends ConsumerWidget {
  const _BookHeader({required this.book, required this.detail});
  final EsjBook book;
  final EsjBookDetail? detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final cover = book.cover;
    final tone =
        cover == null ? null : ref.watch(_coverTint(cover)).valueOrNull;
    final base = EsjTheme.surface(context);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            Color.alphaBlend(
                (tone ?? EsjTheme.accent(context)).withValues(alpha: .23),
                base),
            base
          ],
        ),
      ),
      padding: const EdgeInsets.all(15),
      child: LayoutBuilder(builder: (context, constraints) {
        final narrow = constraints.maxWidth < 302 ||
            MediaQuery.textScalerOf(context).scale(16) > 23;
        final words = Column(
          crossAxisAlignment:
              narrow ? CrossAxisAlignment.center : CrossAxisAlignment.start,
          children: [
            Text(book.title,
                textAlign: narrow ? TextAlign.center : TextAlign.start,
                style: TextStyle(
                    color: EsjTheme.label(context),
                    fontSize: 23,
                    height: 1.18,
                    fontWeight: FontWeight.w800)),
            for (final value in [
              book.author,
              detail?.category,
              detail?.status,
              if (detail?.updated case final update?) '${l.esjNew} · $update',
            ].whereType<String>())
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(value,
                    textAlign: narrow ? TextAlign.center : TextAlign.start,
                    style: TextStyle(
                        color: EsjTheme.secondary(context), fontSize: 14)),
              ),
          ],
        );
        return narrow
            ? Column(children: [
                EsjCover(book, width: 115),
                const SizedBox(height: 12),
                words
              ])
            : Row(children: [
                EsjCover(book, width: 116),
                const SizedBox(width: 18),
                Expanded(child: words)
              ]);
      }),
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
    final allowed = await showCupertinoDialog<bool>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: Text(l.esjExternalChapter),
        content: Text(chapter.url.host),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.commonCancel),
          ),
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.commonOk),
          ),
        ],
      ),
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
    await showCupertinoDialog<void>(
        context: context,
        builder: (context) =>
            CupertinoAlertDialog(title: Text(l.commonFailed), actions: [
              CupertinoDialogAction(
                  onPressed: () => Navigator.pop(context),
                  child: Text(l.commonOk)),
            ]));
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
