import 'package:flutter/cupertino.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

class EsjScroll extends StatelessWidget {
  const EsjScroll({
    super.key,
    required this.title,
    required this.controller,
    required this.sliver,
    this.hasTabBar = false,
  });

  final String title;
  final GlassLargeTitleController controller;
  final Widget sliver;
  final bool hasTabBar;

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
            slivers: [
              const SliverToBoxAdapter(child: SizedBox(height: 50)),
              GlassLargeTitle(text: title, controller: controller),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                    24, 18, 24, (hasTabBar ? 100 : 24) + bottom),
                sliver: sliver,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
