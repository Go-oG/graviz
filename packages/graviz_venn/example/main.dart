import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_venn/graviz_venn.dart';

void main() {
  // 取自 Last.fm 听众数据，单集合表示总人数，双集合表示共同听众数
  const listeners = [
    VennData(sets: ['Bach'], size: 9264),
    VennData(sets: ['Mozart'], size: 3959),
    VennData(sets: ['Philip Glass'], size: 4793),
    VennData(sets: ['Bach', 'Mozart'], size: 1581),
    VennData(sets: ['Bach', 'Philip Glass'], size: 716),
    VennData(sets: ['Mozart', 'Philip Glass'], size: 280),
  ];
  const colors = [Color(0xFF0083FB), Color(0xFF00C9C7), Color(0xFFF78755)];
  final option = ChartOption.custom(
    legend: Legend.none,
    marks: [
      ShapeMark<VennData>(
        dataProvider: ConstDataProvider(listeners),
        layoutTransform: VennMarkLayout(VennConfig(), padding: 16),
        encoders: [
          styleOf(
            (row) => row.sets.join(' ∩ '),
            scale: const ScaleSpec(ranges: colors),
          ),
          opacityOf((row) => row.sets.length > 1 ? 0.001 : 0.5),
        ],
        label: DataLabel.fixed<VennData>(
          formatter: (row) => row.sets.length == 1 ? row.sets.first : null,
          position: LabelPosition.inside,
          style: LabelStyle.text(color: const Color(0xFF1D2129), fontSize: 14),
        ),
        tooltip: Tooltip(
          item: TooltipItemSpec.format<VennData>(
            title: (row) => row.sets.join(' ∩ '),
            value: (row) => row.size.round(),
          ),
        ),
      ),
    ],
    interactions: Interactions.basic(shared: false),
  );

  runApp(
    WidgetsApp(
      color: const Color(0xFFFFFFFF),
      debugShowCheckedModeBanner: false,
      builder: (_, _) => ColoredBox(
        color: const Color(0xFFFFFFFF),
        child: SafeArea(
          child: Center(
            child: SizedBox(width: 720, height: 400, child: Chart(option)),
          ),
        ),
      ),
    ),
  );
}
