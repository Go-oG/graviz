import '../../../model/base.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import '../shared.dart';
import '../../source_code.g.dart';

final compactTreeExample = ExampleItem(
  "紧凑树",
  'assets/previews/relationships/tree/compact_tree.png',
  sourceCode: exampleSources['relationships/tree/compact_tree.dart']!,
  option: ChartOption(
    animation: AnimationSpec.none,
    marks: [
      TreeMark<TreeItem>(layout: TreeCompactLayout(), dataProvider: flareTreeProvider(), encoders: [depthStyleEncoder()]),
    ],
    coord: [CustomCoord()],
  ),
);
