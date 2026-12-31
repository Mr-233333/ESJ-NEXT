import 'dart:io';

import 'package:anx_reader/config/shared_preference_provider.dart';
import 'package:anx_reader/enums/sort_field.dart';
import 'package:anx_reader/enums/sort_order.dart';
import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/models/book.dart';
import 'package:anx_reader/providers/book_filters.dart';
import 'package:anx_reader/providers/book_list.dart';
import 'package:anx_reader/providers/tags.dart';
import 'package:anx_reader/service/book.dart';
import 'package:anx_reader/service/esj/catalog.dart';
import 'package:anx_reader/service/esj/catalog_client.dart';
import 'package:anx_reader/service/esj/library.dart';
import 'package:anx_reader/ui/pages/esj/book.dart';
import 'package:anx_reader/ui/pages/esj/catalog_widgets.dart';
import 'package:anx_reader/ui/pages/esj/store.dart';
import 'package:anx_reader/ui/book_row.dart';
import 'package:anx_reader/ui/pages/start.dart';
import 'package:anx_reader/ui/theme.dart';
import 'package:anx_reader/utils/get_path/get_temp_dir.dart';
import 'package:anx_reader/utils/platform_utils.dart';
import 'package:anx_reader/widgets/bookshelf/book_bottom_sheet.dart';
import 'package:anx_reader/widgets/bookshelf/book_cover.dart';
import 'package:anx_reader/widgets/bookshelf/sync_status_bottom_sheet.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show showModalBottomSheet;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:path/path.dart' as path;

class LibraryContent extends ConsumerStatefulWidget {
  const LibraryContent({super.key});

  @override
  ConsumerState<LibraryContent> createState() => _LibraryContentState();
}

class _LibraryContentState extends ConsumerState<LibraryContent> {
  bool _picking = false;

  Future<void> _import() async {
    if (_picking) return;
    _picking = true;
    try {
      final selection =
          await FilePicker.platform.pickFiles(allowMultiple: true);
      if (selection == null || !mounted) return;
      final files = <File>[];
      for (final item in selection.files) {
        final source = item.path;
        if (source == null) continue;
        final file = File(source);
        if (AnxPlatform.isAndroid) {
          files.add(file);
        } else {
          // The importer deletes its inputs. Never give it the original file.
          final temp = await (await getAnxTempDir()).createTemp('esj-import-');
          files.add(
              await file.copy(path.join(temp.path, path.basename(item.name))));
        }
      }
      if (mounted && files.isNotEmpty) importBookList(files, context, ref);
    } catch (error) {
      if (!mounted) return;
      final l = L10n.of(context);
      await showCupertinoDialog<void>(
        context: context,
        builder: (context) => CupertinoAlertDialog(
          title: Text(l.filePickerFailed(error.toString())),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l.commonOk),
            )
          ],
        ),
      );
    } finally {
      _picking = false;
    }
  }

  Future<T?> _choose<T>(String title, List<(T, String)> options) {
    final l = L10n.of(context);
    return showCupertinoModalPopup<T>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: Text(title),
        actions: [
          for (final (value, label) in options)
            CupertinoActionSheetAction(
                child: Text(label),
                onPressed: () => Navigator.of(context).pop(value)),
        ],
        cancelButton: CupertinoActionSheetAction(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l.commonCancel)),
      ),
    );
  }

  Future<void> _sort() async {
    final l = L10n.of(context);
    final currentOrder = Prefs().sortOrder;
    final nextOrder = currentOrder == SortOrderEnum.ascending
        ? SortOrderEnum.descending
        : SortOrderEnum.ascending;
    final choice =
        await _choose<(SortFieldEnum, SortOrderEnum)>(l.componentSort, [
      for (final field in SortFieldEnum.values)
        ((field, currentOrder), field.getL10n(context)),
      ((Prefs().sortField, nextOrder), nextOrder.getL10n(context)),
    ]);
    if (!mounted || choice == null) return;
    Prefs().sortField = choice.$1;
    Prefs().sortOrder = choice.$2;
    ref.invalidate(bookListProvider);
  }

  Future<void> _tags() async {
    final l = L10n.of(context);
    final tags = ref.read(tagListProvider).valueOrNull ?? [];
    final selected = ref.read(tagSelectionProvider);
    final choice = await _choose<int>(l.bookshelfFilterTagsTooltip, [
      (0, l.esjAll),
      (kNoTagFilterId, l.esjUntagged),
      for (final tag in tags)
        (tag.id, '${selected.contains(tag.id) ? '✓  ' : ''}${tag.name}'),
    ]);
    if (!mounted || choice == null) return;
    final notifier = ref.read(tagSelectionProvider.notifier);
    if (choice == 0) {
      notifier.clear();
    } else {
      notifier.toggle(choice);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = L10n.of(context);
    final groups = ref.watch(bookListProvider);
    final status = ref.watch(readingStatusFilterNotifierProvider);
    final tagsSelected = ref.watch(tagSelectionProvider);
    ref.watch(tagListProvider);
    final books =
        groups.valueOrNull?.expand((group) => group).toList() ?? <Book>[];

    final filters = {
      ReadingStatusFilter.none: strings.esjAll,
      ReadingStatusFilter.reading: strings.bookshelfFilterReading,
      ReadingStatusFilter.finished: strings.bookshelfFilterFinished,
      ReadingStatusFilter.notStarted: strings.bookshelfFilterNotStarted,
    };
    return SliverMainAxisGroup(slivers: [
      SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                CupertinoButton.filled(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  onPressed: _import,
                  child: Text(strings.esjImport),
                ),
                _ToolbarButton(CupertinoIcons.arrow_up_arrow_down,
                    strings.componentSort, _sort),
                _ToolbarButton(CupertinoIcons.tag,
                    strings.bookshelfFilterTagsTooltip, _tags,
                    selected: tagsSelected.isNotEmpty),
                _ToolbarButton(
                    CupertinoIcons.arrow_clockwise,
                    strings.settingsSync,
                    () => showSyncStatusBottomSheet(context)),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                for (final entry in filters.entries)
                  Semantics(
                      selected: status == entry.key,
                      child: CupertinoButton(
                        color: status == entry.key
                            ? EsjTheme.surface(context)
                            : null,
                        borderRadius: BorderRadius.circular(22),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        onPressed: () => ref
                            .read(readingStatusFilterNotifierProvider.notifier)
                            .toggle(entry.key),
                        child: Text(entry.value,
                            style: TextStyle(
                                fontSize: 14,
                                color: status == entry.key
                                    ? EsjTheme.accent(context)
                                    : EsjTheme.secondary(context))),
                      )),
              ],
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
      const _OnlineShelf(),
      if (books.isNotEmpty)
        SliverGrid.builder(
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 188,
            mainAxisSpacing: 24,
            crossAxisSpacing: 18,
            mainAxisExtent: 180 + MediaQuery.textScalerOf(context).scale(61),
          ),
          itemCount: books.length,
          itemBuilder: (_, index) => _ShelfBook(book: books[index]),
        )
      else
        SliverToBoxAdapter(
            child: groups.isLoading
                ? const Center(child: CupertinoActivityIndicator())
                : EsjEmpty(
                    icon: CupertinoIcons.book,
                    title: groups.hasError
                        ? strings.commonFailed
                        : strings.bookshelfTips_1,
                    detail: groups.hasError ? null : strings.bookshelfTips_2,
                    action: groups.hasError ? strings.commonRetry : null,
                    onTap: () => ref.invalidate(bookListProvider),
                  )),
    ]);
  }
}

class _ToolbarButton extends StatelessWidget {
  const _ToolbarButton(this.icon, this.label, this.onTap,
      {this.selected = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) => Semantics(
        label: label,
        selected: selected,
        child: CupertinoButton(
          padding: const EdgeInsets.all(9),
          color: EsjTheme.surface(context),
          onPressed: onTap,
          child: Icon(icon,
              size: 19,
              color: selected
                  ? EsjTheme.accent(context)
                  : EsjTheme.label(context)),
        ),
      );
}

class _ShelfBook extends ConsumerWidget {
  const _ShelfBook({required this.book});
  final Book book;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void actions() {
      showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        builder: (_) => BookBottomSheet(book: book),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
          child: GestureDetector(
        onLongPress: actions,
        child: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => openEsjBook(context, ref, book),
          child: Center(
              child: AspectRatio(
            aspectRatio: 0.69,
            child: BookCover(book: book, radius: 6, decodeAtDisplaySize: true),
          )),
        ),
      )),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
            child: Text(book.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w600))),
        Semantics(
          label: L10n.of(context).readingPageBookDetails,
          child: CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: const Size(32, 28),
            onPressed: actions,
            child: const Icon(CupertinoIcons.ellipsis, size: 16),
          ),
        ),
      ]),
      Text(book.author,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 13, color: EsjTheme.secondary(context))),
      const SizedBox(height: 4),
      Text(readingProgress(book),
          style: TextStyle(fontSize: 12, color: EsjTheme.accent(context))),
    ]);
  }
}

class _OnlineShelf extends ConsumerWidget {
  const _OnlineShelf();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final state = ref.watch(esjSavedBooksProvider);
    final books = state.valueOrNull ?? [];
    if (books.isEmpty && !state.hasError) return const SliverToBoxAdapter();

    return SliverMainAxisGroup(slivers: [
      SliverToBoxAdapter(child: SectionTitle(l.esjOnlineShelf)),
      if (state.hasError)
        SliverToBoxAdapter(
            child: CupertinoButton(
          onPressed: () => ref.invalidate(esjSavedBooksProvider),
          child: Text(l.esjOnlineSaveFailed),
        )),
      SliverList.builder(
        itemCount: books.length,
        itemBuilder: (context, index) {
          final book = books[index];
          return EsjCatalogRow(book,
              onlineLabel: l.esjOnlineBadge,
              onTap: () => openEsjOnlineBook(context, book));
        },
      ),
      const SliverToBoxAdapter(child: SizedBox(height: 18)),
      SliverToBoxAdapter(child: SectionTitle(l.esjLocalBooks)),
    ]);
  }
}

class SearchContent extends StatelessWidget {
  const SearchContent({
    super.key,
    required this.query,
    required this.submitted,
    required this.online,
    required this.onSourceChanged,
    required this.onSubmit,
  });

  final TextEditingController query;
  final ValueNotifier<String> submitted;
  final bool online;
  final ValueChanged<bool> onSourceChanged;
  final ValueChanged<String> onSubmit;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return SliverMainAxisGroup(slivers: [
      SliverToBoxAdapter(
          child: Padding(
        padding: const EdgeInsets.only(bottom: 15),
        child: GlassSegmentedControl(
          segments: [
            GlassSegment(label: l.esjLocalBooks),
            const GlassSegment(label: 'ESJ Zone'),
          ],
          selectedIndex: online ? 1 : 0,
          onSegmentSelected: (index) => onSourceChanged(index == 1),
          quality: GlassQuality.minimal,
          backgroundColor: EsjTheme.surface(context),
          selectedTextStyle: TextStyle(
            color: EsjTheme.label(context),
            fontWeight: FontWeight.w600,
          ),
          unselectedTextStyle: TextStyle(color: EsjTheme.secondary(context)),
        ),
      )),
      if (!online)
        _LocalSearchContent(query: query)
      else
        ValueListenableBuilder<String>(
          valueListenable: submitted,
          builder: (context, term, _) {
            return SliverMainAxisGroup(slivers: [
              SliverToBoxAdapter(
                  child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: query,
                builder: (context, value, _) {
                  final typed = value.text.trim();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (term.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 7),
                          child: SectionTitle(l.esjCatalogResultsFor(term)),
                        ),
                      if (typed.isEmpty || term.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(l.esjCatalogSearchHint,
                              style: TextStyle(
                                  color: EsjTheme.secondary(context))),
                        ),
                      if (typed.isNotEmpty && typed != term)
                        EsjCatalogAction(
                          label: l.contextMenuSearch,
                          onTap: () => onSubmit(typed),
                        ),
                      if (typed.isEmpty && term.isEmpty)
                        _PopularEsjTags(onSelect: onSubmit),
                    ],
                  );
                },
              )),
              if (term.isNotEmpty)
                EsjListContent(
                  key: ValueKey(term),
                  url: EsjCatalog.search(term),
                  onOpen: (book) => openEsjOnlineBook(context, book),
                ),
            ]);
          },
        ),
    ]);
  }
}

class _PopularEsjTags extends ConsumerWidget {
  const _PopularEsjTags({required this.onSelect});
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final tags =
        ref.watch(esjListingProvider(EsjCatalog.originals)).asData?.value.tags;
    if (tags == null || tags.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle(l.esjCatalogPopularTags),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 6, children: [
            for (final tag in tags)
              EsjTagChip(tag,
                  onTap: () => onSelect(EsjCatalog.keyword(tag.url)!)),
          ]),
        ],
      ),
    );
  }
}

class _LocalSearchContent extends ConsumerWidget {
  const _LocalSearchContent({required this.query});
  final TextEditingController query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final books = ref.watch(searchableBooksProvider);
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: query,
      builder: (context, value, _) {
        final needle = value.text.trim().toLowerCase();
        if (needle.isEmpty) {
          return SliverToBoxAdapter(
              child: EsjEmpty(
            icon: CupertinoIcons.search,
            title: l.esjLocalSearch,
          ));
        }
        return books.when(
          loading: () => const SliverToBoxAdapter(
              child: Center(child: CupertinoActivityIndicator())),
          error: (_, __) => SliverToBoxAdapter(
              child: EsjEmpty(
            icon: CupertinoIcons.exclamationmark_circle,
            title: l.commonFailed,
            action: l.commonRetry,
            onTap: () => ref.invalidate(searchableBooksProvider),
          )),
          data: (allBooks) {
            final hits = allBooks
                .where((book) =>
                    book.title.toLowerCase().contains(needle) ||
                    book.author.toLowerCase().contains(needle))
                .toList();
            if (hits.isEmpty) {
              return SliverToBoxAdapter(
                  child: EsjEmpty(
                icon: CupertinoIcons.search,
                title: l.esjNoLocalMatches,
              ));
            }
            return SliverList.builder(
              itemCount: hits.length,
              itemBuilder: (_, index) => EsjBookRow(book: hits[index]),
            );
          },
        );
      },
    );
  }
}
