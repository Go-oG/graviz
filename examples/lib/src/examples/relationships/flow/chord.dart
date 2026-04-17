import '../../../model/base.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

import '../../source_code.g.dart';
import '../network/common.dart';

final chordExample = ExampleItem(
  "和弦图",
  'assets/previews/relationships/flow/chord.png',
  sourceCode: exampleSources['relationships/flow/chord.dart']!,
  option: ChartOption(
    marks: [
      GraphMark<String, double>(
        edgeStyle: randomEdgeStyle,
        layout: ChordLayout(),
        dataProvider: ConstGraphDataProvider(buildDebtGraph()),
      ),
    ],
    coord: [CustomCoord()],
  ),
);
