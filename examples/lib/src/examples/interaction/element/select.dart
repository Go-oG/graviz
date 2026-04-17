import 'package:graviz/graviz.dart';
import 'package:flutter/painting.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final selectExample = ExampleItem(
  '选择',
  'assets/previews/interaction/element/select.gif',
  sourceCode: exampleSources['interaction/element/select.dart']!,
  option: ChartOption(
    padding: const EdgeInsets.fromLTRB(10, 24, 36, 10),
    marks: [
      IntervalMark<Map<String, Object?>>(
        animation: AnimationSpec.none,
        dataProvider: ConstDataProvider([
          {'letter': 'E', 'frequency': 0.12702},
          {'letter': 'T', 'frequency': 0.09056},
          {'letter': 'A', 'frequency': 0.08167},
          {'letter': 'O', 'frequency': 0.07507},
          {'letter': 'I', 'frequency': 0.06966},
        ]),
        encoders: [
          xField('letter'),
          yField('frequency', scale: const ScaleSpec(nice: false, splitCount: 13)),
          Encoder.valueOf(dim: Dim.style, value: const Color(0xFF6391F3)),
        ],
        stateResolver: (states) => switch (states) {
          final s? when s.contains(NodeState.selected) => const TintFilter(Color(0xFFF5BE5D)),
          final s? when s.contains(NodeState.unselected) => const TintFilter(Color(0xFFA2BDF8)),
          _ => null,
        },
      ),
    ],
    coord: [
      Cartesian(
        axisStyles: [
          const AxisSpec.ofX(label: AxisLabel(style: _axisText, padding: 4)),
          AxisSpec.ofY(
            title: const AxisTitle.ofY('frequency', labelStyle: _axisTitle),
            label: AxisLabel(
              style: _axisText,
              padding: 4,
              formatter: (value) => '${((value as num) * 100).round()}%',
            ),
            splitLine: const SplitLine(dash: [3, 4]),
          ),
        ],
      ),
    ],
    toolTip: Tooltip(
      minWidth: 115,
      transitionDuration: Duration.zero,
      item: TooltipItemSpec.field(titleDim: Dim.y, valueDim: Dim.y, shape: ShapeSpec.circle),
    ),
    interactions: [ElementSelect(multiSelect: true), TooltipInteraction(shared: true)],
  ),
);

const _axisText = LabelStyle(
  textStyle: TextStyle(fontSize: 12, color: Color(0xFF969696), fontFamily: 'NotoSansSC'),
);
const _axisTitle = LabelStyle(
  textStyle: TextStyle(fontSize: 12, color: Color(0xFF282828), fontFamily: 'NotoSansSC'),
);
