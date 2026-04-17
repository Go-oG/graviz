import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final lineAggregatedLabelExample = ExampleItem(
  '聚合折线图',
  'assets/previews/charts/line/line_aggregated_label.png',
  sourceCode: exampleSources['charts/line/line_aggregated_label.dart']!,
  option: _buildAggregatedLine(),
);

ChartOption _buildAggregatedLine() {
  final provider = AssetDataProvider(asset: symbolAsset);
  final positions = <Encoder<Map<String, Object?>>>[
    Encoder.of(
      dim: Dim.x,
      fieldName: 'year',
      accessor: (row, _) => symbolDate(row).year,
      scale: const ScaleSpec(domains: [2000, 2010.3], nice: false, tickMethod: LineIntervalTicks(2)),
    ),
    yField(
      'price',
      scale: const ScaleSpec(domains: [5, 562], nice: false, tickMethod: LineIntervalTicks(100)),
    ),
    seriesField('symbol'),
  ];
  final transforms = [
    GroupNTransform(
      groupBy: const [Dim.x, Dim.series],
      reducers: [ReducerItem.of(dim: Dim.y, reducer: Reducers.mean)],
    ),
  ];
  return ChartOption(
    padding: linePadding,
    theme: lineTheme,
    legend: lineLegend,
    coord: [lineAxes(null, 'mean of price', xFormat: (value) => (value as num).round().toString(), xGrid: true)],
    marks: [
      LineMark<Map<String, Object?>>(
        encoders: [...positions, styleField('symbol')],
        dataProvider: provider,
        transforms: transforms,
      ),
      PointMark<Map<String, Object?>>(
        clip: false,
        encoders: [
          ...positions,
          Encoder.valueOf(dim: Dim.style, value: PaintStyle.empty),
          // 线上位置取年度均价，标签取该年度首笔价格
          Encoder.of(dim: Dim.label, accessor: (row, _) => row['price'].toString()),
        ],
        dataProvider: provider,
        transforms: transforms,
        label: DataLabel.of(dim: Dim.label, position: (_) => LabelPosition.centerRight),
      ),
    ],
  );
}
