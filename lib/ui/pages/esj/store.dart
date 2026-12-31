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

void openEsjSections(BuildContext context) {
  final l = L10n.of(context);
  showCupertinoModalPopup<EsjCatalogLink>(
    context: context,
    builder: (context) => Consumer(builder: (context, ref, _) {
      final tags = ref
              .watch(esjListingProvider(EsjCatalog.originals))
              .valueOrNull
              ?.tags ??
          [];
      final links = [(title: l.esjNew, url: EsjCatalog.originals), ...tags];
      return CupertinoActionSheet(
        title: Text(l.esjCatalogSections),
        actions: [
          for (final link in links)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(context, link),
              child: Text(link.title),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(context),
          child: Text(l.commonCancel),
        ),
      );
    }),
  ).then((link) {
    if (context.mounted && link != null) {
      openEsjListing(context, link.title, link.url);
    }
  });
}

class StoreContent extends ConsumerWidget {
  const StoreContent({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final url = EsjCatalog.originals;

    void refresh() {
      ref.read(esjCatalogClientProvider).forget(url);
      ref.invalidate(esjListingProvider(url));
    }

    return ref.watch(esjListingProvider(url)).when(
          loading: () => const SliverToBoxAdapter(
            child: Center(child: CupertinoActivityIndicator()),
          ),
          error: (error, _) => SliverToBoxAdapter(
            child: EsjCatalogError(error, retry: refresh),
          ),
          data: (listing) {
            final books = listing.books;
            if (books.isEmpty) {
              return SliverToBoxAdapter(child: Text(l.esjCatalogNoResults));
            }
            return SliverList.list(children: [
              _Spotlight(book: books.first),
              const SizedBox(height: 22),
              Row(children: [
                Expanded(child: SectionTitle(l.esjNew)),
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  onPressed: () => openEsjListing(context, l.esjNew, url),
                  child: Text(l.esjCatalogSeeAll),
                ),
              ]),
              SizedBox(
                height: 176 + MediaQuery.textScalerOf(context).scale(62),
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: (books.length - 1).clamp(0, 11),
                  separatorBuilder: (_, __) => const SizedBox(width: 14),
                  itemBuilder: (context, index) =>
                      _StoreBook(book: books[index + 1]),
                ),
              ),
              if (listing.tags.isNotEmpty) ...[
                SectionTitle(l.esjCatalogPopularTags),
                const SizedBox(height: 5),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final link in listing.tags) EsjTagChip(link),
                ]),
              ],
              const SizedBox(height: 14),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: CupertinoButton(
                  onPressed: refresh,
                  child: Text(l.commonRefresh),
                ),
              ),
            ]);
          },
        );
  }
}

class EsjTagChip extends StatelessWidget {
  const EsjTagChip(this.link, {super.key});
  final EsjCatalogLink link;

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      borderRadius: BorderRadius.circular(19),
      color: EsjTheme.accent(context).withValues(alpha: .10),
      onPressed: () => openEsjListing(context, link.title, link.url),
      child: Text(link.title,
          style: TextStyle(
            fontSize: 14,
            color: EsjTheme.accent(context),
          )),
    );
  }
}

class _Spotlight extends StatelessWidget {
  const _Spotlight({required this.book});
  final EsjBook book;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: () => openEsjOnlineBook(context, book),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [
              Color.alphaBlend(EsjTheme.accent(context).withValues(alpha: .14),
                  EsjTheme.surface(context)),
              EsjTheme.surface(context),
            ],
          ),
        ),
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          EsjCover(book, width: 100),
          const SizedBox(width: 16),
          Expanded(
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.esjNew,
                  style: TextStyle(
                    color: EsjTheme.accent(context),
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  )),
              const SizedBox(height: 7),
              Text(
                book.title,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: EsjTheme.label(context),
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    height: 1.17),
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
          )),
        ]),
      ),
    );
  }
}

class _StoreBook extends StatelessWidget {
  const _StoreBook({required this.book});
  final EsjBook book;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 112,
        child: CupertinoButton(
          padding: EdgeInsets.zero,
          alignment: AlignmentDirectional.topStart,
          onPressed: () => openEsjOnlineBook(context, book),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            EsjCover(book, width: 112),
            const SizedBox(height: 6),
            Text(book.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 14,
                    color: EsjTheme.label(context),
                    fontWeight: FontWeight.w600)),
            if (book.author case final author?)
              Text(author,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12, color: EsjTheme.secondary(context))),
          ]),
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
