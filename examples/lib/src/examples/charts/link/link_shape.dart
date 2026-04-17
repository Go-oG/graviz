import '../../../model/base.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final linkShapeExample = ExampleItem(
  "link 内置形状",
  'assets/previews/charts/link/link_shape.jpg',
  sourceCode: exampleSources['charts/link/link_shape.dart']!,
  option: ChartOption(
    marks: [
      LineMark<Map<String, Object?>>(
        encoders: [
          Encoder.of(
            dim: Dim.x,
            fieldName: "category",
            accessor: (datum, _) => datum["category"],
          ),
          Encoder.of(
            dim: Dim.y,
            fieldName: "value",
            accessor: (datum, _) => datum["value"],
          ),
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
    interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
  ),
);
