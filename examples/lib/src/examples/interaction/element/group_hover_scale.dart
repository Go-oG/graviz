import 'package:graviz/graviz.dart';
import 'package:flutter/painting.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final groupHoverScaleExample = ExampleItem(
  '分组柱状图元素放大',
  'assets/previews/interaction/element/group_hover_scale.gif',
  sourceCode: exampleSources['interaction/element/group_hover_scale.dart']!,
  option: ChartOption(
    padding: const EdgeInsets.fromLTRB(16, 16, 22, 14),
    legend: const Legend(icon: ShapeSpec.rect),
    coord: [
      Cartesian(
        axisStyles: [
          const AxisSpec.ofX(
            label: AxisLabel(style: _axisText, padding: 4),
            title: AxisTitle('year', align: Align.center, labelStyle: _axisTitle),
          ),
          AxisSpec.ofY(
            title: const AxisTitle.ofY('value', labelStyle: _axisTitle),
            label: AxisLabel(style: _axisText, padding: 4),
            splitLine: const SplitLine(dash: [3, 4]),
          ),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        clip: false,
        tileCache: false,
        animation: AnimationSpec.none,
        encoders: [
          xField('year', scale: const ScaleSpec(outerPadding: 0.12)),
          yField('value', scale: const ScaleSpec(domains: [0, 175], nice: false, splitCount: 4)),
          styleField(
            'type',
            scale: const ScaleSpec(ranges: [Color(0xFF3984F1), Color(0xFF4AD2C1)]),
          ),
        ],
        dataProvider: ConstDataProvider([
          for (final (i, year) in const ['2018', '2019', '2020', '2021'].indexed) ...[
            {'year': year, 'type': 'A', 'value': 100 + i * 20},
            {
              'year': year,
              'type': 'B',
              'value': const [80, 90, 110, 130][i],
            },
          ],
        ]),
        transforms: [const DodgeTransform()],
      ),
    ],
    toolTip: Tooltip(
      minWidth: 115,
      transitionDuration: Duration.zero,
      item: TooltipItemSpec.field(titleDim: Dim.y, valueDim: Dim.y, shape: ShapeSpec.circle),
    ),
    interactions: [_GroupScale(), TooltipInteraction()],
  ),
);

const _axisText = LabelStyle(
  textStyle: TextStyle(fontSize: 12, color: Color(0xFF969696), fontFamily: 'NotoSansSC'),
);
const _axisTitle = LabelStyle(
  textStyle: TextStyle(fontSize: 12, color: Color(0xFF282828), fontFamily: 'NotoSansSC'),
);

class _GroupScale extends ElementHoverScale {
  _GroupScale() : super(hoverScaleRatio: 1.08);

  @override
  void repaintDirty(MarkView view, List<Rect> dirty) {
    final elements = view.getAllElements().whereType<LeafElement>().toList();
    final series = elements
        .where((e) => e.containsState(NodeState.active))
        .firstOrNull
        ?.datum
        .rowDimData(Dim.style);
    for (final element in elements) {
      final scale = series != null && element.datum.rowDimData(Dim.style) == series
          ? hoverScaleRatio
          : 1.0;
      if (element.shape.scaleX == scale) continue;
      dirty.add(element.paintBounds);
      element.shape
        ..transformOrigin = element.boundary.asRect.bottomCenter
        ..scale = scale;
      dirty.add(element.paintBounds);
    }
    super.repaintDirty(view, dirty);
  }
}
