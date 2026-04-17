import '../../../model/base.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

import '../../source_code.g.dart';
import 'common.dart';

final randomLayoutExample = ExampleItem(
  "随机布局",
  'assets/previews/relationships/network/random.png',
  sourceCode: exampleSources['relationships/network/random.dart']!,
  option: ChartOption(
    marks: [
      GraphMark<String, double>(
        edgeStyle: randomEdgeStyle,
        layout: GRandomLayout(),
        dataProvider: ConstGraphDataProvider(buildMiserablesGraph()),
        encoders: networkEncoders(),
      ),
    ],
    coord: [CustomCoord()],
  ),
);
