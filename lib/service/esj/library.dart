import 'dart:io';

import 'package:anx_reader/service/esj/catalog.dart';
import 'package:anx_reader/service/esj/client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

final esjLibraryProvider = Provider<EsjLibrary>((ref) => EsjLibrary());

final esjSavedBooksProvider = FutureProvider<List<EsjBook>>(
  (ref) => ref.watch(esjLibraryProvider).books(),
);

class EsjLibrary {
  Future<Database>? _opening;

  Future<Database> _database() {
    return _opening ??= _open().onError<Object>((error, stack) {
      _opening = null;
      Error.throwWithStackTrace(error, stack);
    });
  }

  Future<Database> _open() async {
    // Keep online entries outside the EPUB and backup database directories.
    final support = await getApplicationSupportDirectory();
    final folder =
        await Directory(p.join(support.path, 'esj')).create(recursive: true);
    return openDatabase(
      p.join(folder.path, 'online-library.db'),
      version: 1,
      onCreate: (db, _) => db.execute('''
        CREATE TABLE online_books (
          book_id TEXT PRIMARY KEY NOT NULL,
          title TEXT NOT NULL,
          author TEXT,
          cover TEXT,
          added_at INTEGER NOT NULL
        )
      '''),
    );
  }

  Future<List<EsjBook>> books() async {
    final db = await _database();
    final rows =
        await db.query('online_books', orderBy: 'added_at DESC, book_id DESC');
    return [
      for (final row in rows)
        EsjBook(
          row['book_id'] as String,
          row['title'] as String,
          author: row['author'] as String?,
          cover: EsjCatalog.coverAddress(
            Uri.https(EsjClient.host, '/'),
            row['cover'] as String?,
          ),
        ),
    ];
  }

  Future<void> add(EsjBook book) async {
    if (EsjCatalog.bookId(book.url) != book.id) return;
    final db = await _database();
    await db.insert(
        'online_books',
        {
          'book_id': book.id,
          'title': book.title,
          'author': book.author,
          'cover': book.cover?.hasQuery == false
              ? EsjCatalog.coverAddress(book.url, book.cover?.toString())
                  ?.toString()
              : null,
          'added_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<void> remove(String id) async {
    final db = await _database();
    await db.delete('online_books', where: 'book_id = ?', whereArgs: [id]);
  }
}
