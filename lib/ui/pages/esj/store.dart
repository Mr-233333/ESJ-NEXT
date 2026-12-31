import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/service/esj/catalog.dart';
import 'package:anx_reader/service/esj/catalog_client.dart';
import 'package:anx_reader/ui/pages/esj/book.dart';
import 'package:anx_reader/ui/pages/esj/catalog_widgets.dart';
import 'package:anx_reader/ui/pages/start.dart' show SectionTitle;
import 'package:anx_reader/ui/scroll.dart';
import 'package:anx_reader/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

void openEsjListing(BuildContext context, String title, Uri url) {
  Navigator.of(context).push(CupertinoPageRoute<void>(
    builder: (_) => _ListingPage(title: title, url: url),
  ));
}

GlassBarItem esjSectionsMenu(BuildContext context) {
  final l = L10n.of(context);
  return GlassBarItem.menu(
    id: 'esj-sections',
    label: l.esjCatalogSections,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 11),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(l.esjCatalogSections,
            style: TextStyle(fontSize: 13, color: EsjTheme.label(context))),
        const SizedBox(width: 5),
        Icon(CupertinoIcons.chevron_down,
            size: 11, color: EsjTheme.secondary(context)),
      ]),
    ),
    menuItems: [
      GlassMenuItem(
        title: l.esjNew,
        isSelected: true,
        onTap: () => openEsjListing(context, l.esjNew, EsjCatalog.originals),
      ),
    ],
  );
}

class StoreContent extends StatelessWidget {
  const StoreContent({super.key, required this.resultsKey});
  final GlobalKey<EsjListContentState> resultsKey;

  @override
  Widget build(BuildContext context) => EsjListContent(
        key: resultsKey,
        url: EsjCatalog.originals,
        onOpen: (book) => openEsjOnlineBook(context, book),
        layout: (books) => SliverToBoxAdapter(child: _StoreShelf(books)),
      );
}

class _StoreShelf extends ConsumerWidget {
  const _StoreShelf(this.books);
  final List<EsjBook> books;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final sources = <Uri>{};
    final candidates = books.take(9).where((book) {
      final url = book.cover;
      return url != null && sources.add(url);
    }).take(3);
    final available = [
      for (final book in candidates)
        if (!ref.watch(esjCoverProvider(book.cover!)).hasError) book,
    ];
    final featured =
        available.length >= 2 && books.length >= 4 ? available : <EsjBook>[];
    final featuredIds = featured.map((book) => book.id).toSet();
    final shelf =
        books.where((book) => !featuredIds.contains(book.id)).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (featured.isNotEmpty) ...[
          _FeaturedWorks(books: featured),
          const SizedBox(height: 18),
        ],
        if (shelf.isNotEmpty)
          Row(children: [
            Expanded(child: SectionTitle(l.esjNew)),
            CupertinoButton(
              padding: const EdgeInsetsDirectional.only(start: 8),
              onPressed: () =>
                  openEsjListing(context, l.esjNew, EsjCatalog.originals),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(l.esjCatalogSeeAll, style: const TextStyle(fontSize: 14)),
                const SizedBox(width: 4),
                const Icon(CupertinoIcons.chevron_forward, size: 11),
              ]),
            ),
          ]),
        if (shelf.isNotEmpty) _ShelfGrid(books: shelf),
      ],
    );
  }
}

class EsjTagChip extends StatelessWidget {
  const EsjTagChip(this.link, {super.key, this.onTap});
  final EsjCatalogLink link;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      borderRadius: BorderRadius.circular(19),
      color: Color.alphaBlend(
        EsjTheme.secondary(context).withValues(alpha: .12),
        EsjTheme.surface(context),
      ),
      onPressed: onTap ?? () => openEsjListing(context, link.title, link.url),
      child: Text(link.title,
          style: TextStyle(
            fontSize: 14,
            color: EsjTheme.label(context),
          )),
    );
  }
}

class _FeaturedWorks extends StatefulWidget {
  const _FeaturedWorks({required this.books});
  final List<EsjBook> books;

  @override
  State<_FeaturedWorks> createState() => _FeaturedWorksState();
}

class _FeaturedWorksState extends State<_FeaturedWorks> {
  final _controller = PageController(viewportFraction: .91);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context);
    return SizedBox(
      height: (scale.scale(20) * 5.8 + scale.scale(13) * 2)
          .clamp(158.0, double.infinity),
      child: PageView.builder(
        controller: _controller,
        padEnds: false,
        itemCount: widget.books.length,
        itemBuilder: (context, index) => Padding(
          padding: const EdgeInsetsDirectional.only(end: 15),
          child: _Spotlight(book: widget.books[index]),
        ),
      ),
    );
  }
}

class _Spotlight extends StatelessWidget {
  const _Spotlight({required this.book});
  final EsjBook book;

  @override
  Widget build(BuildContext context) => CupertinoButton(
        padding: const EdgeInsets.symmetric(vertical: 4),
        alignment: AlignmentDirectional.centerStart,
        onPressed: () => openEsjOnlineBook(context, book),
        child: Row(children: [
          EsjCover(book, width: 98),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  book.title,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: EsjTheme.label(context),
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    height: 1.13,
                  ),
                ),
                if (book.author case final author?) ...[
                  const SizedBox(height: 7),
                  Text(author,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: EsjTheme.secondary(context), fontSize: 13)),
                ],
              ],
            ),
          ),
        ]),
      );
}

class _ShelfGrid extends StatelessWidget {
  const _ShelfGrid({required this.books});
  final List<EsjBook> books;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final width = ((constraints.maxWidth - 36) / 3.3).clamp(76.0, 110.0);
          final scale = MediaQuery.textScalerOf(context);
          final rowHeight = width * 1.48 +
              scale.scale(13) * 2.5 +
              scale.scale(12) * 1.25 +
              10;
          return SizedBox(
            height: rowHeight * 2 + 12,
            child: ListView.separated(
              primary: false,
              padding: EdgeInsets.zero,
              scrollDirection: Axis.horizontal,
              itemCount: (books.length + 1) ~/ 2,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, column) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var row = 0; row < 2; row++)
                    if (column * 2 + row < books.length)
                      Padding(
                        padding: EdgeInsets.only(top: row == 0 ? 0 : 12),
                        child: SizedBox(
                          height: rowHeight,
                          child: _StoreBook(
                            book: books[column * 2 + row],
                            width: width,
                          ),
                        ),
                      ),
                ],
              ),
            ),
          );
        },
      );
}

class _StoreBook extends StatelessWidget {
  const _StoreBook({required this.book, required this.width});
  final EsjBook book;
  final double width;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        child: CupertinoButton(
          padding: EdgeInsets.zero,
          alignment: AlignmentDirectional.topStart,
          onPressed: () => openEsjOnlineBook(context, book),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              EsjCover(book, width: width),
              const SizedBox(height: 6),
              Text(book.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 13,
                      height: 1.2,
                      color: EsjTheme.label(context),
                      fontWeight: FontWeight.w600)),
              if (book.author case final author?)
                Text(author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12,
                        height: 1.2,
                        color: EsjTheme.secondary(context))),
            ],
          ),
        ),
      );
}

class _ListingPage extends StatefulWidget {
  const _ListingPage({required this.url, required this.title});
  final Uri url;
  final String title;

  @override
  State<_ListingPage> createState() => _ListingPageState();
}

class _ListingPageState extends State<_ListingPage> {
  final _results = GlobalKey<EsjListContentState>();

  @override
  Widget build(BuildContext context) => EsjDetailPage(
        title: widget.title,
        actions: [
          GlassBarItem.icon(
            icon: const Icon(CupertinoIcons.arrow_clockwise),
            label: L10n.of(context).commonRefresh,
            onTap: () => _results.currentState?.refresh(),
          ),
        ],
        sliver: EsjListContent(
          key: _results,
          url: widget.url,
          onOpen: (book) => openEsjOnlineBook(context, book),
        ),
      );
}
