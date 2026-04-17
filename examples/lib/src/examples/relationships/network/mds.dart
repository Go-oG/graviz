import '../../../model/base.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

import '../../source_code.g.dart';
import 'common.dart';

final mdsLayoutExample = ExampleItem(
  "MDS 布局",
  'assets/previews/relationships/network/mds.png',
  sourceCode: exampleSources['relationships/network/mds.dart']!,
  option: ChartOption(
    marks: [
      GraphMark<String, double>(
        edgeStyle: randomEdgeStyle,
        layout: GraphMDSLayout(linkDistance: 70),
        dataProvider: ConstGraphDataProvider(buildMiserablesGraph()),
        encoders: networkEncoders(),
      ),
    ],
    coord: [CustomCoord()],
  ),
);
