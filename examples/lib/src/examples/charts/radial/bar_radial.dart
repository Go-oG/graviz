import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart' hide Align, Stack;

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final barRadialExample = ExampleItem(
  "玉珏图",
  'assets/previews/charts/radial/bar_radial.jpg',
  sourceCode: exampleSources['charts/radial/bar_radial.dart']!,
  option: _option,
  builder: (_) => const _RadialBars(),
);

const _colors = [Color(0xFFBAE7FF), Color(0xFF1890FF)];
const _axisText = TextStyle(color: radialAxisColor, fontSize: 12, fontFamily: 'NotoSansSC');
final _option = _build();

ChartOption _build() {
  final dp = ConstDataProvider<Map<String, Object>>([
    {"question": "问题 1", "percent": 0.21},
    {"question": "问题 2", "percent": 0.4},
    {"question": "问题 3", "percent": 0.49},
    {"question": "问题 4", "percent": 0.52},
    {"question": "问题 5", "percent": 0.53},
    {"question": "问题 6", "percent": 0.84},
    {"question": "问题 7", "percent": 1},
    {"question": "问题 8", "percent": 1.2},
  ]);

  return ChartOption(
    marks: [
      IntervalMark<Map<String, Object>>(
        encoders: [
          Encoder.of(
            dim: Dim.x,
            accessor: (e, _) => e['percent'],
            fieldName: 'percent',
            scale: const ScaleSpec(domains: [0, 1.2], nice: false, splitCount: 12),
          ),
          Encoder.of(
            dim: Dim.y,
            accessor: (e, _) => e['question'],
            fieldName: 'question',
            scale: const ScaleSpec(innerPadding: 0.13, outerPadding: 0.065),
          ),
          Encoder.of(
            dim: Dim.style,
            accessor: (e, _) => e['percent'],
            scale: const ScaleSpec(type: ScaleType.color, ranges: _colors, colorInterpolator: RgbInterpolator()),
          ),
        ],
        dataProvider: dp,
      ),
    ],
    coord: [
      Polar(
        outerRadius: const Num.percent(0.96),
        innerRadius: const Num.percent(0.1),
        sweepAngle: const Angle.degrees(270),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        axisStyles: [
          const AxisSpec.ofX(
            label: AxisLabel(inside: false, style: LabelStyle(textStyle: _axisText), showMinLabel: false, padding: 4),
            tick: radialTick,
          ),
          AxisSpec.ofY(label: radialBandLabels(padding: 5, showAll: true), tick: radialTick),
        ],
      ),
    ],
    legend: const Legend(
      type: LegendType.continuous,
      title: DefaultLegendTitle(
        text: 'percent',
        style: LabelStyle(
          textStyle: TextStyle(color: radialTextColor, fontSize: 12, fontWeight: FontWeight.w600),
        ),
        gap: 4,
      ),
      continuous: ContinuousLegendSpec(
        dim: Dim.style,
        size: Size(120, 12),
        labelStyle: LabelStyle(textStyle: _axisText),
      ),
      margin: EdgeInsets.only(left: 10, top: 8, bottom: 3),
    ),
  );
}

class _RadialBars extends StatelessWidget {
  const _RadialBars();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, constraints) => Stack(
      fit: StackFit.expand,
      children: [
        Chart(_option),
        IgnorePointer(
          child: Align(
            alignment: const Alignment(-0.12, -1),
            child: Padding(
              padding: EdgeInsets.only(top: constraints.maxWidth < 440 ? 55 : 32),
              child: const Text(
                'question',
                style: TextStyle(color: radialTextColor, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
