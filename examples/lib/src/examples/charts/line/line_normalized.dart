import 'dart:ui';

import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final lineNormalizedExample = ExampleItem(
  '归一化折线图',
  'assets/previews/charts/line/line_normalized.png',
  sourceCode: exampleSources['charts/line/line_normalized.dart']!,
  option: _buildNormalizedLine(),
);

ChartOption _buildNormalizedLine() {
  final provider = AssetDataProvider(asset: 'assets/data/antv/indices.json');
  final positions = <Encoder<Map<String, Object?>>>[
    Encoder.of(
      dim: Dim.x,
      fieldName: 'Date',
      accessor: (row, _) => calendarPosition(DateTime.parse(row['Date'] as String)),
      scale: ScaleSpec(
        domains: [calendarPosition(DateTime.utc(2013, 5, 13)), calendarPosition(DateTime.utc(2018, 7, 20))],
        nice: false,
        tickMethod: const LineIntervalTicks(12),
      ),
    ),
    yField(
      'Close',
      scale: const ScaleSpec(type: ScaleType.log, domains: [0.58, 6.2], nice: false),
    ),
  ];
  final transforms = [
    const NormalizeMarkTransform(groupBy: [Dim.series], basis: NormalizeType.first, clamp: false),
  ];
  return ChartOption(
    padding: linePadding,
    theme: lineTheme,
    legend: lineLegend,
    coord: [lineAxes(null, '↑ Change in price (%)', xFormat: calendarYear)],
    marks: [
      LineMark<Map<String, Object?>>(
        encoders: [...positions, seriesField('Symbol'), styleField('Symbol')],
        dataProvider: provider,
        transforms: transforms,
      ),
      PointMark<Map<String, Object?>>(
        clip: false,
        encoders: [
          ...positions,
          seriesField('Symbol'),
          Encoder.valueOf(dim: Dim.style, value: PaintStyle.empty),
          Encoder.of(
            dim: Dim.label,
            accessor: (row, _) => row['Date'] == '2018-05-11T00:00:00.000Z' ? row['Symbol'] : null,
          ),
        ],
        dataProvider: provider,
        transforms: transforms,
        label: DataLabel.of(
          dim: Dim.label,
          position: (_) => LabelPosition.centerRight,
          offset: (element) => switch ((element as LeafElement).datum.rowDimData(Dim.label)) {
            'AAPL' => const Offset(0, 3),
            'MSFT' => const Offset(0, -3),
            _ => Offset.zero,
          },
        ),
      ),
    ],
  );
}
