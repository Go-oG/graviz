import '../../../model/base.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

import '../../source_code.g.dart';
import 'common.dart';

final concentricLayoutExample = ExampleItem(
  "同心圆布局",
  'assets/previews/relationships/network/concentric.png',
  sourceCode: exampleSources['relationships/network/concentric.dart']!,
  option: ChartOption(
    marks: [
      GraphMark<String, double>(
        edgeStyle: randomEdgeStyle,
        layout: GConcentricLayout(),
        dataProvider: ConstGraphDataProvider(buildMiserablesGraph()),
        encoders: networkEncoders(),
      ),
    ],
    coord: [CustomCoord()],
  ),
);
