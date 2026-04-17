import '../../../model/base.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

import '../../source_code.g.dart';
import 'common.dart';

final circularLayoutExample = ExampleItem(
  "环形布局",
  'assets/previews/relationships/network/circular.png',
  sourceCode: exampleSources['relationships/network/circular.dart']!,
  option: ChartOption.custom(
    marks: [
      GraphMark<String, double>(
        edgeStyle: randomEdgeStyle,
        layout: GCircularLayout(),
        dataProvider: ConstGraphDataProvider(buildMiserablesGraph()),
        encoders: networkEncoders(),
      ),
    ],
  ),
);
