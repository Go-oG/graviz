import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

final axisMultiExample = ExampleItem(
  '多坐标轴',
  'assets/previews/components/axis/axis_multi.png',
  sourceCode: exampleSources['components/axis/axis_multi.dart']!,
  option: ChartOption(
    animation: AnimationSpec.none,
    legend: const Legend(show: false),
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(
            title: AxisTitle('letter', align: Align.center),
            label: AxisLabel(interval: 0, padding: 4),
          ),
          AxisSpec.ofY(
            title: AxisTitle.ofY('frequency'),
            label: AxisLabel(formatter: _percent),
            splitLine: SplitLine(dash: [2, 3]),
          ),
          AxisSpec.ofY(scaleId: 'right', align: Align.end),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        dataProvider: AssetDataProvider(asset: 'assets/data/antv/alphabet.json'),
        encoders: [
          xField('letter'),
          yField(
            'frequency',
            scale: const ScaleSpec(domains: [0, .12702], interval: .02, nice: false),
          ),
          Encoder.valueOf(dim: Dim.style, value: const Color(0xff3285f9)),
        ],
      ),
      // 透明锚点为右轴绑定独立比例尺。
      PointMark<Map<String, Object?>>(
        dataProvider: ConstDataProvider(const [
          {'letter': 'A', 'right': 0},
        ]),
        encoders: [
          xField('letter'),
          yField(
            'right',
            scaleId: 'right',
            independent: true,
            scale: const ScaleSpec(domains: [0, 10], interval: 2, nice: false),
          ),
          Encoder.valueOf(dim: Dim.style, value: const Color(0x00000000)),
        ],
      ),
    ],
    interactions: const [],
  ),
);

String _percent(Object? value) => '${((value as num) * 100).round()}%';
