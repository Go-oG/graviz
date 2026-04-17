import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final lineSeriesVarColorExample = ExampleItem(
  "系列颜色编码折线图",
  'assets/previews/charts/line/line_series_var_color.png',
  sourceCode: exampleSources['charts/line/line_series_var_color.dart']!,
  option: _buildSeriesColorLine(),
);

ChartOption _buildSeriesColorLine() {
  final dp = AssetDataProvider(asset: symbolAsset);
  return ChartOption(
    padding: linePadding,
    theme: lineTheme,
    legend: lineColorLegend('price'),
    coord: [lineAxes(null, 'price', xFormat: calendarYear, xGrid: true)],
    marks: [
      LineMark<Map<String, Object?>>(
        lineStyle: const MonotoneXCurve(smooth: 0.45),
        clip: false,
        encoders: [
          calendarX(symbolDate, months: 24),
          yField(
            'price',
            scale: const ScaleSpec(domains: [5, 725], nice: false, tickMethod: LineIntervalTicks(100)),
          ),
          Encoder.valueOf(dim: Dim.width, value: 7),
          Encoder.of(
            dim: Dim.style,
            fieldName: 'price',
            accessor: (e, _) => e['price'],
            scale: ScaleSpec(type: ScaleType.color, domains: [0, 720], ranges: Palette.schemeYlGnBu[9]!),
          ),
          seriesField<Map<String, Object?>>('symbol'),
        ],
        dataProvider: dp,
      ),
    ],
  );
}
