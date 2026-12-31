import 'package:anx_reader/config/shared_preference_provider.dart';
import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/page/home_page/ai_page.dart';
import 'package:anx_reader/page/home_page/notes_page.dart';
import 'package:anx_reader/page/home_page/statistics_page.dart';
import 'package:anx_reader/page/search/search_page.dart';
import 'package:anx_reader/ui/book_row.dart';
import 'package:anx_reader/ui/theme.dart';
import 'package:anx_reader/utils/env_var.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show AppBar, IconButton, Scaffold;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

class StartContent extends ConsumerWidget {
  const StartContent({super.key, required this.openLibrary});
  final VoidCallback openLibrary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final recent = ref.watch(recentBooksProvider);

    void openTool(String title, Widget page, {bool searchNotes = false}) {
      Navigator.of(context).push(CupertinoPageRoute<void>(
        builder: (routeContext) => Scaffold(
          appBar: AppBar(title: Text(title), actions: [
            if (searchNotes)
              IconButton(
                tooltip: l.searchBooksOrNotes,
                icon: const Icon(CupertinoIcons.search),
                onPressed: () => Navigator.of(routeContext).push(
                  CupertinoPageRoute<void>(builder: (_) => const SearchPage()),
                ),
              ),
          ]),
          body: page,
        ),
      ));
    }

    final tools = [
      if (Prefs().bottomNavigatorShowStatistics)
        GlassListTile(
          leading: const Icon(CupertinoIcons.chart_bar),
          title: Text(l.navBarStatistics),
          trailing: GlassListTile.chevron,
          onTap: () => openTool(l.navBarStatistics, const StatisticPage()),
        ),
      if (Prefs().bottomNavigatorShowNote)
        GlassListTile(
          leading: const Icon(CupertinoIcons.doc_text),
          title: Text(l.navBarNotes),
          trailing: GlassListTile.chevron,
          onTap: () =>
              openTool(l.navBarNotes, const NotesPage(), searchNotes: true),
        ),
      if (Prefs().bottomNavigatorShowAI && EnvVar.enableAIFeature)
        GlassListTile(
          leading: const Icon(CupertinoIcons.sparkles),
          title: Text(l.navBarAI),
          trailing: GlassListTile.chevron,
          onTap: () => showHomeAiSheet(context),
        ),
    ];

    return SliverList.list(children: [
      SectionTitle(l.esjContinue),
      recent.when(
        data: (books) => books.isEmpty
            ? EsjEmpty(
                icon: CupertinoIcons.book,
                title: l.esjEmpty,
                action: l.esjLibraryAction,
                onTap: openLibrary,
              )
            : EsjBookRow(book: books.first, featured: true),
        error: (_, __) => EsjEmpty(
            icon: CupertinoIcons.exclamationmark_circle,
            title: l.commonFailed,
            action: l.commonRetry,
            onTap: () => ref.invalidate(recentBooksProvider)),
        loading: () => const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CupertinoActivityIndicator())),
      ),
      if ((recent.valueOrNull?.length ?? 0) > 1) ...[
        const SizedBox(height: 30),
        SectionTitle(l.esjRecent),
        for (final book in recent.valueOrNull!.skip(1)) EsjBookRow(book: book),
      ],
      if (tools.isNotEmpty) ...[
        const SizedBox(height: 32),
        SectionTitle(l.esjTools),
        GlassGroupedSection(
            surfaceStyle: GlassSurfaceStyle.solid, children: tools),
      ],
    ]);
  }
}

class StoreContent extends StatelessWidget {
  const StoreContent({super.key});

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return SliverToBoxAdapter(
        child: EsjEmpty(
      icon: CupertinoIcons.square_grid_2x2,
      title: l.esjStoreOffline,
      detail: l.esjStoreOfflineDetail,
    ));
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key});
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Semantics(
            header: true,
            child: Text(title,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: EsjTheme.label(context),
                ))),
      );
}

class EsjEmpty extends StatelessWidget {
  const EsjEmpty(
      {super.key,
      required this.icon,
      required this.title,
      this.detail,
      this.action,
      this.onTap});
  final IconData icon;
  final String title;
  final String? detail, action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: EsjTheme.surface(context),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 25, color: EsjTheme.accent(context)),
                const SizedBox(height: 14),
                Text(title,
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w600)),
                if (detail != null) ...[
                  const SizedBox(height: 8),
                  Text(detail!,
                      style: TextStyle(
                          height: 1.4, color: EsjTheme.secondary(context))),
                ],
                if (action != null && onTap != null) ...[
                  const SizedBox(height: 8),
                  CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: onTap,
                      child: Text(action!)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
