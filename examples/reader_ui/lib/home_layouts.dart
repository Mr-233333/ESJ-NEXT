import 'package:flutter/widgets.dart';

/// Layout shared by the statistics page.
class StatisticsBody extends StatelessWidget {
  const StatisticsBody({
    required this.title,
    required this.dashboard,
    required this.chart,
    required this.dateBooks,
    this.controller,
    this.margin = 8,
    super.key,
  });

  final Widget title, dashboard, chart, dateBooks;
  final ScrollController? controller;
  final double margin;

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: margin),
      child: Column(
        children: [
          title,
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth > 600) {
                  return Row(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [dashboard, chart],
                          ),
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: ListView(
                          controller: controller,
                          children: [dateBooks],
                        ),
                      ),
                    ],
                  );
                }
                return ListView(
                  padding: const EdgeInsets.only(bottom: 80),
                  controller: controller,
                  children: [
                    dashboard,
                    chart,
                    const SizedBox(height: 20),
                    dateBooks,
                  ],
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}
