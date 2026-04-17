import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final lineSampleExample = ExampleItem(
  "数据样本折线图",
  'assets/previews/charts/line/line_sample.png',
  sourceCode: exampleSources['charts/line/line_sample.dart']!,
  option: _buildSampleLine(),
);

ChartOption _buildSampleLine() {
  final dp = AssetDataProvider(asset: stockAsset);
  final List<Encoder<Map<String, Object?>>> encodes = [
    calendarX(stockDate),
    yField('close', scale: const ScaleSpec(nice: false, tickMethod: LineIntervalTicks(100))),
  ];
  return ChartOption(
    padding: linePadding,
    theme: lineTheme,
    coord: [lineAxes('date', 'close', xFormat: calendarYear, xGrid: true)],
    marks: [
      LineMark<Map<String, Object?>>(
        encoders: [
          ...encodes,
          Encoder.of(dim: Dim.series, fieldName: '', accessor: (e, _) => "1"),
        ],
        dataProvider: dp,
        transforms: [
          SampleMarkTransform(thresholds: 200, groupBy: [Dim.series], strategy: SampleStrategy.lttb),
        ],
      ),
    ],
  );
}
