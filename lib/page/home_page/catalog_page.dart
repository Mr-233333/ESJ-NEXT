import 'package:anx_reader/l10n/generated/L10n.dart';
import 'package:anx_reader/widgets/common/reader_sheet.dart';
import 'package:flutter/material.dart';

class DemoBook {
  const DemoBook(
      this.title, this.author, this.description, this.sky, this.land, this.sun);
  final String title, author, description;
  final Color sky, land, sun;
}

const demoBooks = [
  DemoBook('潮汐邮局', '唐小满', '退潮后才开门的邮局，收下了一封从明天寄来的信。新来的投递员要赶在涨潮前，找到一座已经沉没的村庄。',
      Color(0xff194862), Color(0xff489590), Color(0xffffdea2)),
  DemoBook('候鸟以北', '林渡', '跟随一枚脱落的脚环，年轻的观鸟人沿着迁徙路线北上。她在不同城市的屋顶，遇见了守候同一只白鹤的人。',
      Color(0xff743248), Color(0xffd36d53), Color(0xffffdda9)),
  DemoBook(
      '第七码头',
      'Mira Lin',
      '连日大雾让航船停在了港外，旧电台却不断收到靠岸的请求。守夜人翻开地图，发现港口一直只有六座码头。',
      Color(0xff263654),
      Color(0xff5969a6),
      Color(0xffd7e7ff)),
  DemoBook('山海慢车', '周青禾', '一列慢车，一本手写时刻表，十二处即将消失的小站。末班车上的旅客约好，每个人讲一个关于故乡的故事。',
      Color(0xff274e43), Color(0xff83a475), Color(0xffffdea2)),
  DemoBook('落日在别处', '何照', '一位专拍日落的摄影师来到极昼的小镇。在不用追赶黄昏的夏天，她第一次把镜头转向身边的人。',
      Color(0xff833932), Color(0xffe7a35e), Color(0xfffff2c5)),
  DemoBook('月球留声室', '苏弦', '月面档案馆收藏着地球上已经消失的声音。整理员发现一盘空白磁带，每次播放都会多出几秒陌生的雨声。',
      Color(0xff3d3157), Color(0xff886a93), Color(0xffffd3ca)),
];

List<DemoBook> searchDemoBooks(String input) {
  final query = input.trim().toLowerCase();
  if (query.isEmpty) return const [];
  return demoBooks
      .where((book) =>
          book.title.toLowerCase().contains(query) ||
          book.author.toLowerCase().contains(query))
      .toList();
}

class CatalogPage extends StatefulWidget {
  const CatalogPage({super.key, required this.search, this.controller});
  final bool search;
  final ScrollController? controller;

  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  final query = TextEditingController();

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  void showBook(DemoBook book) {
    FocusScope.of(context).unfocus();
    showReaderSheet<void>(
      context: context,
      initialHeight: .68,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 36),
        child: Column(children: [
          SizedBox(width: 134, child: _Cover(book)),
          const SizedBox(height: 22),
          Text(book.title, style: Theme.of(context).textTheme.headlineSmall),
          Text(book.author, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 16),
          Text(book.description,
              style: Theme.of(context)
                  .textTheme
                  .bodyLarge
                  ?.copyWith(height: 1.65)),
          const SizedBox(height: 18),
          const _DemoNotice(),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = L10n.of(context);
    final text = Theme.of(context).textTheme;
    final results = searchDemoBooks(query.text);
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: ListView(
            controller: widget.controller,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 112),
            children: [
              Text(widget.search ? strings.contextMenuSearch : strings.esjStore,
                  style: text.headlineLarge
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              const _DemoNotice(),
              if (widget.search) ...[
                const SizedBox(height: 22),
                TextField(
                  controller: query,
                  onChanged: (_) => setState(() {}),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: strings.esjSearchHint,
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: query.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: MaterialLocalizations.of(context)
                                .deleteButtonTooltip,
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => setState(query.clear),
                          ),
                    filled: true,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                        borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 20),
                if (results.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 32),
                    child: Text(
                        query.text.trim().isEmpty
                            ? strings.startTypingToSearch
                            : strings.esjNoMatches,
                        textAlign: TextAlign.center,
                        style: text.bodyLarge),
                  ),
                for (final book in results)
                  InkWell(
                    onTap: () => showBook(book),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(children: [
                        SizedBox(width: 70, child: _Cover(book)),
                        const SizedBox(width: 16),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text(book.title, style: text.titleMedium),
                              Text(book.author, style: text.bodyMedium),
                              const SizedBox(height: 6),
                              Text(book.description,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.bodySmall),
                            ])),
                      ]),
                    ),
                  ),
              ] else
                for (final (index, label)
                    in [strings.esjNew, strings.esjPopular].indexed) ...[
                  const SizedBox(height: 28),
                  Text(label,
                      style: text.titleLarge
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 14),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    for (final book in demoBooks.skip(index * 3).take(3)) ...[
                      if (book != demoBooks[index * 3])
                        const SizedBox(width: 14),
                      Expanded(
                        child: InkWell(
                          onTap: () => showBook(book),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _Cover(book),
                                const SizedBox(height: 10),
                                Text(book.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: text.titleSmall?.copyWith(
                                        fontWeight: FontWeight.bold)),
                                Text(book.author,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: text.bodySmall),
                              ]),
                        ),
                      ),
                    ],
                  ]),
                ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DemoNotice extends StatelessWidget {
  const _DemoNotice();
  @override
  Widget build(BuildContext context) => Text(L10n.of(context).esjDemo,
      style: Theme.of(context)
          .textTheme
          .labelLarge
          ?.copyWith(color: Theme.of(context).colorScheme.primary));
}

class _Cover extends StatelessWidget {
  const _Cover(this.book);
  final DemoBook book;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: AspectRatio(
          aspectRatio: .69,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x24000000),
                    blurRadius: 9,
                    offset: Offset(0, 4))
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: CustomPaint(
                painter: _Landscape(book),
                child: FractionallySizedBox(
                  widthFactor: .8,
                  heightFactor: .20,
                  alignment: const Alignment(0, -.74),
                  child: FittedBox(
                      child: Text(book.title,
                          style: const TextStyle(
                              fontFamily: 'SourceHanSerif',
                              fontWeight: FontWeight.w700,
                              color: Colors.white))),
                ),
              ),
            ),
          ),
        ),
      );
}

class _Landscape extends CustomPainter {
  const _Landscape(this.book);
  final DemoBook book;

  @override
  void paint(Canvas canvas, Size size) {
    final index = demoBooks.indexOf(book);
    canvas.scale(size.width / 100, size.height / 145);
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [book.sky, book.land],
      ).createShader(const Rect.fromLTWH(0, 0, 100, 145));
    canvas.drawPaint(paint);
    paint.shader = null;
    canvas.drawCircle(Offset(27.0 + index % 3 * 22, 66 + index * 3.0),
        13.0 + index * 2, paint..color = book.sun);
    for (var layer = 0; layer < 4; layer++) {
      final y = 82.0 + layer * 14;
      final rise = (layer + index).isEven ? 24.0 : -24.0;
      final path = Path()
        ..moveTo(0, y)
        ..cubicTo(36, y + rise, 60, y - rise, 100, y - rise * .45)
        ..lineTo(100, 145)
        ..lineTo(0, 145)
        ..close();
      canvas.drawPath(
          path, paint..color = Color.lerp(book.land, book.sky, layer / 3)!);
    }
    canvas.drawRect(const Rect.fromLTWH(3, 0, 1.2, 145),
        paint..color = const Color(0x24ffffff));
  }

  @override
  bool shouldRepaint(_Landscape oldDelegate) => oldDelegate.book != book;
}
