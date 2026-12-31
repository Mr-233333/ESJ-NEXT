import 'package:anx_reader/dao/book.dart';
import 'package:anx_reader/models/book.dart';
import 'package:anx_reader/providers/book_list.dart';
import 'package:anx_reader/service/book.dart';
import 'package:anx_reader/ui/theme.dart';
import 'package:anx_reader/widgets/bookshelf/book_cover.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final recentBooksProvider = FutureProvider.autoDispose<List<Book>>(
  (ref) => bookDao.selectRecentBooks(),
);

final searchableBooksProvider = FutureProvider.autoDispose<List<Book>>(
  (ref) {
    ref.watch(bookListProvider);
    return bookDao.selectNotDeleteBooks();
  },
);

Future<void> openEsjBook(BuildContext context, WidgetRef ref, Book book) async {
  FocusScope.of(context).unfocus();
  await pushToReadingPage(ref, context, book);
  if (!context.mounted) return;
  ref.invalidate(bookListProvider);
  ref.invalidate(recentBooksProvider);
  ref.invalidate(searchableBooksProvider);
}

String readingProgress(Book book) => book.readingPercentage.isFinite
    ? '${(book.readingPercentage.clamp(0.0, 1.0) * 100).round()}%'
    : '0%';

class EsjBookRow extends ConsumerWidget {
  const EsjBookRow({super.key, required this.book, this.featured = false});
  final Book book;
  final bool featured;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = featured ? 88.0 : 46.0;
    return CupertinoButton(
      padding: EdgeInsets.all(featured ? 16 : 10),
      color: featured ? EsjTheme.surface(context) : null,
      borderRadius: BorderRadius.circular(20),
      onPressed: () => openEsjBook(context, ref, book),
      child: Row(
        children: [
          BookCover(
              book: book,
              width: width,
              height: width * 1.46,
              radius: 5,
              decodeAtDisplaySize: true),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(book.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: featured ? 21 : 16,
                        fontWeight: FontWeight.w600,
                        color: EsjTheme.label(context))),
                const SizedBox(height: 4),
                Text(book.author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 14, color: EsjTheme.secondary(context))),
                const SizedBox(height: 10),
                Text(readingProgress(book),
                    style: TextStyle(
                        fontSize: 13, color: EsjTheme.accent(context))),
              ],
            ),
          ),
          Icon(CupertinoIcons.chevron_forward,
              size: 14, color: EsjTheme.secondary(context)),
        ],
      ),
    );
  }
}
