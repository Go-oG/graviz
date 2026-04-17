import 'package:graviz/graviz.dart';
import 'package:flutter/painting.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final highlightExample = ExampleItem(
  '高亮',
  'assets/previews/interaction/element/highlight.gif',
  sourceCode: exampleSources['interaction/element/highlight.dart']!,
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
    interactions: [_BandHighlight(), TooltipInteraction(shared: true)],
  ),
);

const _axisText = LabelStyle(
  textStyle: TextStyle(fontSize: 12, color: Color(0xFF969696), fontFamily: 'NotoSansSC'),
);
const _axisTitle = LabelStyle(
  textStyle: TextStyle(fontSize: 12, color: Color(0xFF282828), fontFamily: 'NotoSansSC'),
);

// 指示带使用实际 BandScale 的宽度，因此随图表宽度一起变化。
class _BandHighlight extends AxisIndicatorInteraction {
  _BandHighlight()
    : super(
        indicators: const [
          Indicator(
            axisDim: AxisDim.x,
            style: PaintStyle.fill(fillColor: Color(0x184D83BA)),
            label: LabelStyle(show: false),
            snapMode: SnapMode.nearestX,
          ),
        ],
      );
}
