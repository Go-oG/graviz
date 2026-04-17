import '../../../model/base.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import '../shared.dart';
import '../../source_code.g.dart';

final mindMapExample = ExampleItem(
  "思维导图",
  'assets/previews/relationships/tree/mind_map.png',
  sourceCode: exampleSources['relationships/tree/mind_map.dart']!,
  option: ChartOption(
    animation: AnimationSpec.none,
    marks: [
      TreeMark<TreeItem>(
        layout: TreeMindMapLayout(),
        dataProvider: flareTreeProvider(),
        encoders: [depthStyleEncoder()],
      ),
    ],
    coord: [CustomCoord()],
  ),
);
