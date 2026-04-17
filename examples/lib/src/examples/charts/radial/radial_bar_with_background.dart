import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart' hide Stack;

import '../../../data/radials_data.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final radialBarWithBackgroundExample = ExampleItem(
  "带背景的玉珏图",
  _preview,
  sourceCode: exampleSources['charts/radial/radial_bar_with_background.dart']!,
  option: _option,
  builder: (_) => const _DurationChart(),
);

const _preview = 'assets/previews/charts/radial/radial_bar_with_background.png';
final _option = _build();

ChartOption _build() {
  final dp = ConstDataProvider<Map<String, Object>>(RadialsData.durationBuckets);

  return ChartOption(
    marks: [
      IntervalMark<Map<String, Object>>(
        encoders: [
          Encoder.of(
            dim: Dim.y,
            accessor: (e, _) => e['type'],
            scale: const ScaleSpec(domains: RadialsData.durationDomains),
          ),
          Encoder.of(
            dim: Dim.x,
            accessor: (e, _) => 0.2,
            scale: const ScaleSpec(domains: [0, 0.2], nice: false),
          ),
          Encoder.valueOf(dim: Dim.style, value: const Color(0xFF1F1F1F)),
        ],
        dataProvider: dp,
        corner: Corner.all(20),
        padAngle: Angle.degrees(1),
      ),
      IntervalMark<Map<String, Object>>(
        encoders: [
          Encoder.of(
            dim: Dim.y,
            accessor: (e, _) => e['type'],
            scale: const ScaleSpec(domains: RadialsData.durationDomains),
          ),
          Encoder.of(
            dim: Dim.x,
            accessor: (e, _) => e['value'],
            scale: const ScaleSpec(domains: [0, 0.2], nice: false),
          ),
          Encoder.of(
            dim: Dim.style,
            accessor: (e, _) => _isHighDuration(e) ? 'high' : 'low',
            scale: const ScaleSpec(domains: ['low', 'high'], ranges: [Color(0xFF5889EE), Color(0xFFF44B4D)]),
          ),
        ],
        dataProvider: dp,
        corner: Corner.all(20),
        padAngle: Angle.degrees(1),
      ),
    ],
    coord: [
      Polar(innerRadius: const Num.percent(0.355), outerRadius: const Num.percent(0.98), axisStyles: hiddenRadialAxes),
    ],
    toolTip: const Tooltip(
      item: FieldTooltipItemSpec(titleDim: Dim.y, valueDim: Dim.x),
    ),
    theme: ChartTheme.light.copyWith(background: const Color(0xFF141414)),
  );
}

class _DurationChart extends StatelessWidget {
  const _DurationChart();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Stack(
      fit: StackFit.expand,
      children: [
        Chart(_option),
        IgnorePointer(
          child: Center(
            child: SizedBox.square(
              dimension: (constraints.biggest.shortestSide * 0.14).clamp(0.0, 96.0),
              // 复用缩略图中央的吉祥物，圆环由图表数据渲染
              child: FittedBox(
                child: SizedBox.square(
                  dimension: 96,
                  child: ClipRect(
                    child: OverflowBox(
                      minWidth: 1036,
                      maxWidth: 1036,
                      minHeight: 709,
                      maxHeight: 709,
                      child: Image.asset(_preview, excludeFromSemantics: true),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

bool _isHighDuration(Map<String, Object> e) {
  final type = e['type'];
  return type == '10-30分' || type == '30+分';
}
