import 'package:flutter/widgets.dart' hide Align;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final autoTooltipExample = ExampleItem.of(
  '自动提示',
  'assets/previews/interaction/event/auto_tooltip.webp',
  sourceCode: exampleSources['interaction/event/auto_tooltip.dart']!,
  builder: (_) => const _Example(),
);

class _Example extends StatefulWidget {
  const _Example();
  @override
  State<_Example> createState() => _ExampleState();
}

class _ExampleState extends State<_Example> {
  late final _option = _build();

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: const Color(0xFFFFFFFF), child: Chart(_option));

  ChartOption _build() {
    final data = ConstDataProvider<Map<String, Object?>>([
      for (final (i, genre) in const ['Sports', 'Strategy', 'Action', 'Shooter', 'Other'].indexed)
        {
          'genre': genre,
          'sold': const [48, 115, 120, 350, 150][i],
        },
    ]);
    final encoders = <Encoder<Map<String, Object?>>>[
      xField('genre'),
      yField('sold', scale: const ScaleSpec(domains: [0, 350], nice: false, splitCount: 7)),
      styleField(
        'genre',
        scale: const ScaleSpec(
          ranges: [
            Color(0xFF2888FE),
            Color(0xFF25C5C8),
            Color(0xFFF39159),
            Color(0xFFD687FE),
            Color(0xFF7E6CFC),
          ],
        ),
      ),
    ];
    final bars = IntervalMark<Map<String, Object?>>(
      dataProvider: data,
      animation: AnimationSpec.none,
      encoders: encoders,
    );
    return ChartOption(
      padding: const EdgeInsets.fromLTRB(16, 10, 24, 14),
      legend: const Legend(
        maxWidth: null,
        icon: ShapeSpec.rect,
        margin: EdgeInsets.only(bottom: 10),
      ),
      coord: [
        Cartesian(
          axisStyles: [
            const AxisSpec.ofX(title: AxisTitle('genre', align: Align.center)),
            AxisSpec.ofY(
              title: const AxisTitle.ofY('sold'),
              splitLine: const SplitLine(dash: [3, 4]),
            ),
          ],
        ),
      ],
      marks: [bars],
      toolTip: Tooltip(
        minWidth: 130,
        transitionDuration: Duration.zero,
        fixPosition: const [Num.percent(.56), Num.percent(.28)],
        item: TooltipItemSpec.format<Map<String, Object?>>(
          title: (_) => 'sold',
          value: (row) => row['sold'],
          desc: (row) => '${row['sold']}',
          shape: ShapeSpec.circle,
        ),
      ),
      interactions: [
        TooltipInteraction(
          showOnTap: true,
          initialTarget: TooltipTarget.where((datum) => datum.rowDimData(Dim.x) == 'Action'),
          disableAutoHide: true,
        ),
      ],
    );
  }
}
