import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final lineBasicExample = ExampleItem(
  "普通折线图",
  'assets/previews/charts/line/line_basic.png',
  sourceCode: exampleSources['charts/line/line_basic.dart']!,
  option: ChartOption(
    padding: linePadding,
    theme: lineTheme,
    coord: [lineAxes('date', 'close', xFormat: calendarYear, xGrid: true)],
    marks: [
      LineMark<Map<String, Object?>>(
        encoders: [
          calendarX(stockDate),
          yField<Map<String, Object?>>(
            'close',
            scale: const ScaleSpec(nice: false, tickMethod: LineIntervalTicks(100)),
          ),
        ],
        dataProvider: AssetDataProvider(asset: stockAsset),
      ),
    ],
  ),
);
