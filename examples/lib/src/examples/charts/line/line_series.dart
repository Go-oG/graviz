import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final lineSeriesExample = ExampleItem(
  "系列折线图",
  'assets/previews/charts/line/line_series.png',
  sourceCode: exampleSources['charts/line/line_series.dart']!,
  option: _buildSeriesLine(),
);

ChartOption _buildSeriesLine() {
  return ChartOption(
    padding: linePadding,
    theme: lineTheme,
    coord: [
      lineAxes(
        'date',
        'unemployment',
        xFormat: (value) => calendarYear(value) == '2000' ? '' : calendarYear(value),
        xGrid: true,
      ),
    ],
    marks: [
      LineMark<Map<String, Object?>>(
        encoders: [
          calendarX(stockDate, months: 24),
          yField('unemployment', scale: const ScaleSpec(nice: false, tickMethod: LineIntervalTicks(2))),
          seriesField('division'),
          Encoder.valueOf(dim: Dim.style, value: lineBlue),
        ],
        dataProvider: AssetDataProvider(asset: 'assets/data/alipay/728a4bdc-9d0b-49e0-a92f-6320a6cddeed.csv'),
      ),
    ],
  );
}
