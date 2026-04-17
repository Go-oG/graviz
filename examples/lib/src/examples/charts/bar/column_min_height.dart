import '../../../model/base.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final columnMinHeightExample = ExampleItem(
  "限制高度的柱形图",
  'assets/previews/charts/bar/column_min_height.png',
  sourceCode: exampleSources['charts/bar/column_min_height.dart']!,
  option: ChartOption(
    marks: [
      IntervalMark<Map<String, Object>>(
        encoders: [
          xField<Map<String, Object>>('genre', fieldName: 'genre'),
          yField<Map<String, Object>>('sold', fieldName: 'sold'),
          styleField<Map<String, Object>>('genre'),
          Encoder.valueOf(dim: Dim.minHeight, value: 20),
        ],
        dataProvider: ConstDataProvider([
          {"genre": 'Sports', "sold": 0},
          {"genre": 'Strategy', "sold": 115},
          {"genre": 'Action', "sold": 120},
          {"genre": 'Shooter', "sold": 350},
          {"genre": 'Other', "sold": 150},
        ]),
      ),
    ],
  ),
);
