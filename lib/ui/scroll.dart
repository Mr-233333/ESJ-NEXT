import 'package:anx_reader/ui/theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

class EsjScroll extends StatelessWidget {
  const EsjScroll({
    super.key,
    required this.title,
    required this.controller,
    required this.sliver,
    this.topBarHeight = 0,
    this.bottomBarHeight = 0,
    this.onRefresh,
  });

  final String title;
  final GlassLargeTitleController controller;
  final Widget sliver;
  final double topBarHeight, bottomBarHeight;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: CustomScrollView(
            controller: controller.scrollController,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            physics: onRefresh == null
                ? null
                : const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics()),
            slivers: [
              if (onRefresh case final refresh?)
                CupertinoSliverRefreshControl(onRefresh: refresh),
              GlassLargeTitle(
                text: title,
                controller: controller,
                padding: EdgeInsetsDirectional.fromSTEB(
                  EsjTheme.pageInset,
                  topBarHeight + 10,
                  EsjTheme.pageInset,
                  5,
                ),
                fontWeight: FontWeight.w800,
                color: EsjTheme.label(context),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(EsjTheme.pageInset, 12,
                    EsjTheme.pageInset, bottomBarHeight + bottom + 12),
                sliver: sliver,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shared appearance and about layout with space for the pinned back button.
class EsjDetailPage extends StatefulWidget {
  const EsjDetailPage({
    super.key,
    required this.title,
    this.children = const [],
    this.sliver,
    this.actions = const [],
  });

  final String title;
  final List<Widget> children;
  final Widget? sliver;
  final List<GlassBarItem> actions;

  @override
  State<EsjDetailPage> createState() => _EsjDetailPageState();
}

class _EsjDetailPageState extends State<EsjDetailPage> {
  final _title = GlassLargeTitleController();

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bar = GlassAppBar.pinned(
      title: Text(widget.title),
      actions: widget.actions,
      surfaceStyle: GlassAppBarSurfaceStyle.transparent,
      largeTitleController: _title,
    );

    return EsjTheme(
      grouped: true,
      child: GlassScaffold(
        backgroundColor: EsjTheme.background(context, grouped: true),
        enableBackgroundSampling: false,
        edgeStyle: GlassScrollEdgeStyle.soft,
        topEdgeFadeExtent: 8,
        appBar: bar,
        body: EsjScroll(
          title: widget.title,
          controller: _title,
          topBarHeight: bar.preferredSize.height,
          sliver: widget.sliver ?? SliverList.list(children: widget.children),
        ),
      ),
    );
  }
}
