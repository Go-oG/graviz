import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

final tooltipClickLineExample = ExampleItem(
  '点击系列图提示',
  'assets/previews/components/tooltip/tooltip_click_line.png',
  sourceCode: exampleSources['components/tooltip/tooltip_click_line.dart']!,
  option: _chart(),
);

ChartOption _chart() {
  final data = AssetDataProvider(asset: 'assets/data/antv/alphabet.json');
  final axes = <Encoder<Map<String, Object?>>>[
    xField('letter'),
    yField('frequency', scale: const ScaleSpec(domains: [0, .12702], nice: false, interval: .02)),
  ];
  final mark = LineMark<Map<String, Object?>>(
    dataProvider: data,
    encoders: [
      ...axes,
      styleValue(const PaintStyle.stroke(strokeColor: Color(0xff3285f9), strokeWidth: 1.2)),
    ],
  );
  return ChartOption(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
    animation: AnimationSpec.none,
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(
            title: AxisTitle("letter", align: Align.center),
            label: AxisLabel(interval: 0, padding: 4),
          ),
          AxisSpec.ofY(
            title: AxisTitle.ofY('frequency'),
            label: AxisLabel(formatter: _percent),
            splitLine: SplitLine(dash: [2, 3]),
          ),
        ],
      ),
    ],
    marks: [mark],
    toolTip: const Tooltip(
      minWidth: 118,
      item: FieldTooltipItemSpec(
        valueDim: Dim.y,
        titleDim: Dim.y,
        shape: ShapeSpec.circle,
        style: PaintStyle.fill(fillColor: Color(0xff3285f9)),
      ),
      transitionDuration: Duration.zero,
    ),
    interactions: [
      TooltipInteraction(
        events: const [TriggerEvent.tap],
        showOnTap: true,
        shared: true,
        crosshair: Crosshair.x,
        initialTarget: TooltipTarget.where((datum) => datum.rowDimData(Dim.x) == 'Q'),
        anchor: (view, position, _) =>
            Offset(position.dx, view.coord.globalOffset.dy + view.coord.windowBox.top + 12),
      ),
    ],
  );
}

String _percent(Object? value) => '${((value as num) * 100).round()}%';
