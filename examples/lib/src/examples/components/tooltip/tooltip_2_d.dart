import 'package:flutter/widgets.dart' hide Align, Animation;
import 'package:graviz/graviz.dart';

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

final tooltip2DExample = ExampleItem(
  '多维度提示',
  'assets/previews/components/tooltip/tooltip_2_d.gif',
  sourceCode: exampleSources['components/tooltip/tooltip_2_d.dart']!,
  option: ChartOption(
    animation: AnimationSpec.none,
    legend: const Legend(icon: ShapeSpec.circle, maxWidth: null),
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(
            title: AxisTitle('height', align: Align.center),
            splitLine: SplitLine(dash: [2, 3]),
          ),
          AxisSpec.ofY(
            title: AxisTitle.ofY('weight'),
            splitLine: SplitLine(dash: [2, 3]),
          ),
        ],
      ),
    ],
    marks: [
      PointMark<Map<String, Object?>>(
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/6b4aa721-b039-49b9-99d8-540b3f87d339.json',
        ),
        expectedStyleType: StyleType.side,
        encoders: [
          xField(
            'height',
            scale: const ScaleSpec(domains: [146, 199], nice: false, interval: 10, start0: false),
          ),
          yField(
            'weight',
            scale: const ScaleSpec(domains: [40, 121], nice: false, interval: 20, start0: false),
          ),
          styleField('gender', scale: const ScaleSpec(ranges: _colors)),
          Encoder.valueOf(dim: Dim.width, value: 5),
          Encoder.valueOf(dim: Dim.height, value: 5),
        ],
      ),
    ],
    toolTip: Tooltip(
      title: '',
      minWidth: 115,
      item: const FieldTooltipItemSpec(titleDim: Dim.x, valueDim: Dim.y),
      itemBuilder: (item, _) {
        final datum = item.element.datum;
        final gender = datum.rowDimData(Dim.style);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$gender', style: const TextStyle(color: Color(0xff757575))),
            _dimension('height', datum.rowDimData(Dim.x), item.style.pickColor),
            _dimension('weight', datum.rowDimData(Dim.y), item.style.pickColor),
          ],
        );
      },
    ),
    interactions: [
      LegendFilter(enableHover: false),
      TooltipInteraction(shared: false, clickLock: true),
    ],
  ),
);

const _colors = [
  PaintStyle.stroke(strokeColor: Color(0xff3285f9)),
  PaintStyle.stroke(strokeColor: Color(0xff40c5c8)),
];

Widget _dimension(String name, Object? value, Color? color) {
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      DecoratedBox(
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: const SizedBox.square(dimension: 7),
      ),
      const SizedBox(width: 5),
      SizedBox(width: 48, child: Text(name)),
      Text('$value'),
    ],
  );
}
