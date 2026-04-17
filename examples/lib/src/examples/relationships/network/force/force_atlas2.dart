import '../../../../model/base.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

import '../../../source_code.g.dart';
import '../common.dart';

final forceAtlas2Example = ExampleItem(
  "ForceAtlas2 布局",
  'assets/previews/relationships/network/force/force_atlas2.png',
  sourceCode: exampleSources['relationships/network/force/force_atlas2.dart']!,
  option: ChartOption(
    marks: [
      GraphMark<String, double>(
        edgeStyle: randomEdgeStyle,
        layout: ForceAtlas2Layout(),
        dataProvider: ConstGraphDataProvider(buildMiserablesGraph()),
        encoders: networkEncoders(),
      ),
    ],
    coord: [CustomCoord()],
  ),
);
