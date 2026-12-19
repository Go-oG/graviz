import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final trainScheduleExample = ExampleItem(
  '列车运行时距图',
  'assets/previews/charts/line/train_schedule.png',
  sourceCode: exampleSources['charts/line/train_schedule.dart']!,
  option: ChartOption(
    marks: [
      LineMark<Map<String, Object?>>(
        encoders: [
          xOf((datum) => datum["distance"], fieldName: "distance"),
          yOf((datum) => datum["time"], fieldName: "time", scale: const ScaleSpec(type: ScaleType.time)),
          styleOf((datum) => datum["type"], fieldName: "type"),
          seriesOf((datum) => datum["number"], fieldName: "number"),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/antv/train.json',
        ),
        transforms: [],
      ),
    ],
    interactions: Interactions.basic(),
  ),
);
