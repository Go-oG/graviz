import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final areaExample = ExampleItem(
  '配置线性渐变-面积图',
  'assets/previews/style/graphic/area.png',
  sourceCode: exampleSources['style/graphic/area.dart']!,
  option: ChartOption(
    padding: const EdgeInsets.fromLTRB(13, 10, 12, 12),
    legend: const Legend(show: false),
    coord: [
      Cartesian(
        axisStyles: [
          AxisSpec.ofX(
            label: AxisLabel(
              style: _axisLabel,
              formatter: (value) => (value as num).round().toString(),
            ),
            splitLine: const SplitLine(dash: [3, 3]),
            tick: null,
          ),
          const AxisSpec.ofY(
            title: AxisTitle.ofY('price', labelStyle: _axisTitle),
            label: AxisLabel(style: _axisLabel),
            splitLine: SplitLine(dash: [3, 3]),
            tick: null,
          ),
        ],
      ),
    ],
    marks: [
      AreaMark<Map<String, Object?>>(
        dataProvider: AssetDataProvider(
          asset: 'assets/data/antv/stocks.json',
          transform: [FilterTransform((row) => row['symbol'] == 'GOOG')],
        ),
        encoders: [
          Encoder.of(
            dim: Dim.x,
            fieldName: 'date',
            accessor: _year,
            scale: const ScaleSpec(start0: false, nice: false, interval: 1),
          ),
          yField('price', scale: const ScaleSpec(domains: [0, 720], nice: false, splitCount: 7)),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.fill(
              fillGradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xff329cff), Color(0xffa4d3f0), Color(0xfffcfeff)],
              ),
            ),
          ),
        ],
      ),
    ],
    interactions: [TooltipInteraction(shared: true)],
  ),
);

const _axisLabel = LabelStyle(
  textStyle: TextStyle(color: Color(0xff90969b), fontSize: 11, fontFamily: 'NotoSansSC'),
);

double _year(Map<String, Object?> row, int index) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final parts = (row['date'] as String).split(' ');
  return int.parse(parts[2]) + months.indexOf(parts.first) / 12;
}

const _axisTitle = LabelStyle(
  textStyle: TextStyle(color: Color(0xff303030), fontSize: 13, fontFamily: 'NotoSansSC'),
);
