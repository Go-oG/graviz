import '../../../model/base.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import '../shared.dart';
import '../../source_code.g.dart';

final d3TreeExample = ExampleItem(
  "D3 树",
  'assets/previews/relationships/tree/d3_tree.png',
  sourceCode: exampleSources['relationships/tree/d3_tree.dart']!,
  option: ChartOption(
    animation: AnimationSpec.none,
    marks: [
      TreeMark<TreeItem>(
        layout: TreeD3Layout(),
        dataProvider: flareTreeProvider(),
        encoders: [depthStyleEncoder()],
      ),
    ],
    coord: [CustomCoord()],
  ),
);
