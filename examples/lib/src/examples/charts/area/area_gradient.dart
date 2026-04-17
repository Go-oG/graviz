import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final areaGradientExample = ExampleItem(
  "渐变色面积图",
  'assets/previews/charts/area/area_gradient.png',
  sourceCode: exampleSources['charts/area/area_gradient.dart']!,
  option: _buildGradientArea(),
);

ChartOption _buildGradientArea() {
  final dp = AssetDataProvider(
    asset: 'assets/data/antv/stocks.json',
    transform: [
      FilterTransform((e) {
        return e['symbol'] == 'GOOG';
      }),
    ],
  );

  final List<Encoder<Map<String, Object?>>> encodes = [
    Encoder.of(
      dim: Dim.x,
      fieldName: 'date',
      accessor: (row, _) => _stockMonth(row['date'] as String),
      scale: const ScaleSpec(start0: false, nice: false, tickMethod: AreaCalendarTicks(12)),
    ),
    yField('price', scale: const ScaleSpec(nice: false, interval: 100)),
  ];

  final style = PaintStyle.fill(
    fillGradient: LinearGradient(
      colors: [Color(0xFFFFFFFF), Color(0xFF327C35)],
      begin: Alignment.bottomCenter,
      end: Alignment.topCenter,
    ),
  );

  return ChartOption(
    padding: areaPadding,
    coord: [
      Cartesian(
        axisStyles: [
          AxisSpec.ofX(
            label: areaAxisLabel.copyWith(formatter: areaCalendarLabel),
            splitLine: areaGrid,
          ),
          AxisSpec.ofY(
            title: AxisTitle.ofY('price', labelStyle: areaAxisTitleStyle),
            label: areaAxisLabel,
            splitLine: areaGrid,
          ),
        ],
      ),
    ],
    marks: [
      AreaMark<Map<String, Object?>>(
        encoders: [
          ...encodes,
          Encoder.of(dim: Dim.style, accessor: (e, _) => style),
        ],
        dataProvider: dp,
      ),
      LineMark<Map<String, Object?>>(
        encoders: [
          ...encodes,
          Encoder.of(
            dim: Dim.style,
            accessor: (e, _) =>
                PaintStyle.stroke(strokeColor: const Color(0xff126000), strokeWidth: 2),
          ),
        ],
        dataProvider: dp,
      ),
    ],
  );
}

double _stockMonth(String date) {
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
  final parts = date.split(' ');
  return int.parse(parts.last) + months.indexOf(parts.first) / 12;
}
