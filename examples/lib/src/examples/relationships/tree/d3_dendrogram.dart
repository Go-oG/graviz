import '../../../model/base.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import '../shared.dart';
import '../../source_code.g.dart';

final d3DendrogramExample = ExampleItem(
  "D3 树状图",
  'assets/previews/relationships/tree/d3_dendrogram.png',
  sourceCode: exampleSources['relationships/tree/d3_dendrogram.dart']!,
  option: ChartOption(
    animation: AnimationSpec.none,
    marks: [
      TreeMark<TreeItem>(
        layout: TreeD3DendrogramLayout(),
        dataProvider: flareTreeProvider(),
        encoders: [depthStyleEncoder()],
      ),
    ],
    coord: [CustomCoord()],
  ),
);
