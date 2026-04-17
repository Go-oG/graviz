import 'package:material_ui/material_ui.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final rankTrendAreaExample = ExampleItem(
  "排名趋势面积图",
  'assets/previews/charts/area/rank_trend_area.png',
  sourceCode: exampleSources['charts/area/rank_trend_area.dart']!,
  option: _buildRankTrendArea(),
);

ChartOption _buildRankTrendArea() {
  const months = ['一月', '二月', '三月', '四月', '五月', '六月', '七月', '八月', '九月', '十月', '十一月', '十二月'];
  const ranks = [200, 160, 100, 80, 99, 36, 40, 20, 12, 15, 6, 1];
  final data = [
    for (var i = 0; i < months.length; i++) {'month': months[i], 'rank': ranks[i]},
  ];
  final style = PaintStyle(
    fillGradient: const LinearGradient(
      colors: [Color(0xFFFFFFFF), Color(0xFF7EC2F3), Color(0xFF1890FF)],
      stops: [0, 0.9, 1],
      begin: Alignment.bottomCenter,
      end: Alignment.topCenter,
    ),
    strokeColor: const Color(0xFF1890FF),
    strokeWidth: 2,
  );
  return ChartOption(
    padding: areaPadding,
    theme: ChartTheme.light.copyWith(
      background: Colors.transparent,
      plotBackground: Colors.transparent,
    ),
    coord: [
      Cartesian(
        axisStyles: [
          const AxisSpec.ofX(label: areaAxisLabel),
          AxisSpec.ofY(
            splitLine: areaGrid,
            label: areaAxisLabel.copyWith(
              formatter: (value) => '第${200 - (value as num).round()}名',
            ),
          ),
        ],
      ),
    ],
    marks: [
      AreaMark<Map<String, Object?>>(
        encoders: [
          xField<Map<String, Object?>>('month'),
          Encoder.of(
            dim: Dim.y,
            fieldName: 'rank',
            accessor: (datum, _) => 200 - (datum['rank'] as int),
            scale: const ScaleSpec(domains: [0, 199], nice: false, tickMethod: _RankTicks()),
          ),
          Encoder.of(dim: Dim.style, accessor: (_, _) => style),
        ],
        dataProvider: ConstDataProvider(data),
        lineStyle: MonotoneXCurve(smooth: 0.35),
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: true, crosshairsX: true)],
  );
}

class _RankTicks implements TickMethod {
  const _RankTicks();

  @override
  List<num> ticks(num start, num stop, [int? count, TickOption? options]) => const [
    0,
    50,
    100,
    170,
    199,
  ];
}
