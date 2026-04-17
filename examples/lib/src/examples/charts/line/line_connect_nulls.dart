import 'dart:ui';

import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final lineConnectNullsExample = ExampleItem(
  '缺失折线图',
  'assets/previews/charts/line/line_connect_nulls.png',
  sourceCode: exampleSources['charts/line/line_connect_nulls.dart']!,
  option: _buildMissingLine(),
);

ChartOption _buildMissingLine() {
  final provider = AssetDataProvider(
    asset: stockAsset,
    transform: [FilterTransform<Map<String, Object?>>((row) => stockDate(row).month >= 4)],
  );
  const closeScale = ScaleSpec(nice: false, tickMethod: LineIntervalTicks(100));
  return ChartOption(
    padding: linePadding,
    theme: lineTheme,
    coord: [lineAxes('date', 'close', xFormat: calendarYear, xGrid: true)],
    marks: [
      LineMark<Map<String, Object?>>(
        encoders: [
          calendarX(stockDate),
          yField('close', scale: closeScale),
          Encoder.valueOf(dim: Dim.style, value: const Color(0xFF9FA3A7)),
        ],
        dataProvider: provider,
      ),
      LineMark<Map<String, Object?>>(
        encoders: [
          calendarX(stockDate),
          yField('close', scale: closeScale),
          Encoder.of(dim: Dim.series, accessor: (row, _) => stockDate(row).year),
          Encoder.valueOf(dim: Dim.style, value: lineBlue),
        ],
        dataProvider: provider,
      ),
    ],
  );
}
