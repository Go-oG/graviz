import '../../../model/base.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import '../shared.dart';
import '../../source_code.g.dart';

final indentedTreeExample = ExampleItem(
  "缩进树",
  'assets/previews/relationships/tree/indented.png',
  sourceCode: exampleSources['relationships/tree/indented.dart']!,
  option: ChartOption(
    animation: AnimationSpec.none,
    marks: [
      TreeMark<TreeItem>(
        layout: TreeIndentedLayout(),
        dataProvider: flareTreeProvider(),
        encoders: [depthStyleEncoder()],
      ),
    ],
    coord: [CustomCoord()],
  ),
);
