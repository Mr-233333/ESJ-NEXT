import 'package:anx_reader/config/shared_preference_provider.dart';
import 'package:anx_reader/dao/book.dart';
import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/models/book.dart';
import 'package:anx_reader/page/home_page/ai_page.dart';
import 'package:anx_reader/page/home_page/notes_page.dart';
import 'package:anx_reader/page/home_page/settings_page.dart';
import 'package:anx_reader/page/home_page/statistics_page.dart';
import 'package:anx_reader/service/book.dart';
import 'package:anx_reader/utils/env_var.dart';
import 'package:anx_reader/widgets/bookshelf/book_cover.dart';
import 'package:anx_reader_ui/anx_ui.dart' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final recentBooksProvider = FutureProvider.autoDispose<List<Book>>(
  (ref) => bookDao.selectRecentBooks(),
);

class StartPage extends ConsumerWidget {
  const StartPage({super.key, this.controller, required this.openLibrary});

  final ScrollController? controller;
  final VoidCallback openLibrary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = L10n.of(context);
    final theme = Theme.of(context);
    final accent = ui.AnxTheme.of(context).accent;
    final heading =
        theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold);

    Future<void> openTool(String label, Widget page) async {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (context) => Scaffold(
          appBar: AppBar(title: Text(label)),
          body: SafeArea(top: false, child: page),
        ),
      ));
      if (context.mounted) ref.invalidate(recentBooksProvider);
    }

    Widget shortcut(ui.AnxGlyph icon, String label, VoidCallback action) =>
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: action,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 4),
              child: Column(children: [
                ui.AnxLineIcon(icon, color: accent, size: 26),
                const SizedBox(height: 8),
                Text(label,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelLarge),
              ]),
            ),
          ),
        );

    final tools = [
      if (Prefs().bottomNavigatorShowStatistics)
        shortcut(ui.AnxGlyph.bars, strings.navBarStatistics,
            () => openTool(strings.navBarStatistics, const StatisticPage())),
      if (Prefs().bottomNavigatorShowNote)
        shortcut(ui.AnxGlyph.note, strings.navBarNotes,
            () => openTool(strings.navBarNotes, const NotesPage())),
      if (Prefs().bottomNavigatorShowAI && EnvVar.enableAIFeature)
        shortcut(ui.AnxGlyph.spark, strings.navBarAI,
            () => showHomeAiSheet(context)),
    ];
    final recent = ref.watch(recentBooksProvider);
    final books = recent.valueOrNull ?? const <Book>[];

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 112),
            children: [
              Row(children: [
                Expanded(
                    child: Text(strings.esjHome,
                        style: theme.textTheme.headlineLarge
                            ?.copyWith(fontWeight: FontWeight.w800))),
                IconButton(
                  tooltip: strings.navBarSettings,
                  icon: ui.AnxLineIcon(ui.AnxGlyph.settings, color: accent),
                  onPressed: () =>
                      openTool(strings.navBarSettings, const SettingsPage()),
                ),
              ]),
              const SizedBox(height: 26),
              Text(strings.esjContinue, style: heading),
              const SizedBox(height: 14),
              if (books.isNotEmpty)
                _ReadingCard(book: books.first, featured: true)
              else if (recent.isLoading)
                const SizedBox(
                    height: 165,
                    child: Center(child: CircularProgressIndicator()))
              else
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color.alphaBlend(accent.withValues(alpha: .07),
                        theme.colorScheme.surfaceContainer),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(children: [
                      ui.AnxLineIcon(ui.AnxGlyph.book, size: 48, color: accent),
                      const SizedBox(height: 14),
                      Text(
                          recent.hasError
                              ? strings.commonFailed
                              : strings.esjEmpty,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyLarge),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                          onPressed: openLibrary,
                          icon: const Icon(Icons.add_rounded),
                          label: Text(strings.esjLibraryAction)),
                    ]),
                  ),
                ),
              if (tools.isNotEmpty) ...[
                const SizedBox(height: 30),
                Text(strings.esjTools, style: heading),
                const SizedBox(height: 14),
                Material(
                    color: theme.colorScheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(20),
                    child: Row(children: tools)),
              ],
              if (books.length > 1) ...[
                const SizedBox(height: 30),
                Text(strings.esjRecent, style: heading),
                const SizedBox(height: 8),
                for (final book in books.skip(1)) _ReadingCard(book: book),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ReadingCard extends ConsumerWidget {
  const _ReadingCard({required this.book, this.featured = false});
  final Book book;
  final bool featured;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final progress = book.readingPercentage.isFinite
        ? book.readingPercentage.clamp(0.0, 1.0)
        : 0.0;
    final tag = 'start-cover-${book.id}';
    return Material(
      color: featured ? theme.colorScheme.surfaceContainer : Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () async {
          await pushToReadingPage(ref, context, book, heroTag: tag);
          if (context.mounted) ref.invalidate(recentBooksProvider);
        },
        child: Padding(
          padding: featured
              ? const EdgeInsets.all(18)
              : const EdgeInsets.symmetric(vertical: 10),
          child: Row(children: [
            Hero(
                tag: tag,
                child: SizedBox(
                  width: featured ? 92 : 52,
                  height: featured ? 136 : 76,
                  child: BookCover(book: book),
                )),
            const SizedBox(width: 16),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(book.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: featured
                          ? theme.textTheme.titleLarge
                          : theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(book.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                        child: LinearProgressIndicator(
                            value: progress,
                            borderRadius: BorderRadius.circular(4))),
                    const SizedBox(width: 8),
                    Text('${(progress * 100).round()}%',
                        style: theme.textTheme.labelMedium),
                  ]),
                ])),
          ]),
        ),
      ),
    );
  }
}
