import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

final tooltipExample = ExampleItem(
  '提示',
  'assets/previews/components/tooltip/tooltip.gif',
  sourceCode: exampleSources['components/tooltip/tooltip.dart']!,
  option: _chart(),
);

ChartOption _chart() {
  final mark = IntervalMark<Map<String, Object?>>(
    dataProvider: AssetDataProvider(asset: 'assets/data/antv/alphabet.json'),
    encoders: [
      xField('letter'),
      yField('frequency', scale: const ScaleSpec(domains: [0, .12702], nice: false, interval: .02)),
      Encoder.valueOf(
        dim: Dim.style,
        value: const PaintStyle.fill(fillColor: Color(0xff3285f9)),
      ),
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
    interactions: [TooltipInteraction(shared: false, clickLock: true)],
  );
}

String _percent(Object? value) => '${((value as num) * 100).round()}%';
