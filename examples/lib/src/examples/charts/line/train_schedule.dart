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
          Encoder.of(
            dim: Dim.x,
            fieldName: "distance",
            accessor: (datum, _) => datum["distance"],
          ),
          Encoder.of(
            dim: Dim.y,
            fieldName: "time",
            accessor: (datum, _) => datum["time"],
            scale: const ScaleSpec(type: ScaleType.time),
          ),
          Encoder.of(
            dim: Dim.style,
            fieldName: "type",
            accessor: (datum, _) => datum["type"],
          ),
          Encoder.of(
            dim: Dim.series,
            fieldName: "number",
            accessor: (datum, _) => datum["number"],
          ),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/antv/train.json',
        ),
        transforms: [],
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
  ),
);
