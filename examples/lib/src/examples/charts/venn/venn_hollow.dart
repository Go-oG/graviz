import '../../../model/base.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

// TODO 实现有问题
final vennHollowExample = ExampleItem(
  "空心韦恩图",
  'assets/previews/charts/venn/venn_hollow.png',
  sourceCode: exampleSources['charts/venn/venn_hollow.dart']!,
  option: ChartOption(
    marks: [
      IntervalMark<Map<String, Object?>>(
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
          Encoder.of(
            dim: Dim.style,
            fieldName: "key",
            accessor: (datum, _) => datum["key"],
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
