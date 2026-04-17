import 'package:dart_dagre/dart_dagre.dart' as dagre;
import '../../../model/base.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

import '../../source_code.g.dart';
import 'common.dart';

final dagreLayoutExample = ExampleItem(
  "Dagre 布局",
  'assets/previews/relationships/network/dagre.png',
  sourceCode: exampleSources['relationships/network/dagre.dart']!,
  option: ChartOption(
    marks: [
      GraphMark<String, double>(
        edgeStyle: randomEdgeStyle,
        layout: GDagreTransform(
          dagre.DagreConfig(rankDir: dagre.RankDir.ttb, nodeSep: 28, rankSep: 55, edgeSep: 16),
          (source, target) => const DagreEdgeConfig(
            minLen: 1,
            labelOffset: 8,
            width: 0,
            height: 0,
            labelPos: dagre.LabelPosition.center,
          ),
        ),
        dataProvider: ConstGraphDataProvider(buildFlareGraph(maxNodes: 42)),
        encoders: rectNetworkEncoders(),
      ),
    ],
    coord: [CustomCoord()],
  ),
);
