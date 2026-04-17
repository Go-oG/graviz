import '../../../model/base.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import '../shared.dart';
import '../../source_code.g.dart';

final dendrogramExample = ExampleItem(
  "树状图",
  'assets/previews/relationships/tree/dendrogram.png',
  sourceCode: exampleSources['relationships/tree/dendrogram.dart']!,
  option: ChartOption(
    animation: AnimationSpec.none,
    marks: [
      TreeMark<TreeItem>(
        layout: TreeDendrogramLayout(),
        dataProvider: flareTreeProvider(),
        encoders: [depthStyleEncoder()],
      ),
    ],
    coord: [CustomCoord()],
  ),
);
