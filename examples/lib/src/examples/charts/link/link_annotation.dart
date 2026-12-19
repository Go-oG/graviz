import '../../../model/base.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final linkAnnotationExample = ExampleItem(
  "Link 辅助线",
  'assets/previews/charts/link/link_annotation.png',
  sourceCode: exampleSources['charts/link/link_annotation.dart']!,
  option: ChartOption(
    marks: [
      LineMark<Map<String, Object?>>(
        encoders: [
          xOf((datum) => datum["m"], fieldName: "m"),
          yOf((datum) => datum["f"], fieldName: "f"),
        ],
        dataProvider: ConstDataProvider<Map<String, Object?>>([
          {"category": "A", "value": 28, "series": "Alpha"},
          {"category": "B", "value": 42, "series": "Alpha"},
          {"category": "C", "value": 35, "series": "Alpha"},
          {"category": "D", "value": 50, "series": "Alpha"},
        ]),
        transforms: [],
      ),
    ],
    interactions: Interactions.basic(),
  ),
);
