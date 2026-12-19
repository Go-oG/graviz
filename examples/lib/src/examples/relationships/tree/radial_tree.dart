import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final radialTreeExample = TreeExample<String>(
  '径向树',
  'assets/previews/relationships/tree/radial_tree.png',
  sourceCode: exampleSources['relationships/tree/radial_tree.dart']!,
  option: ChartOption.custom(
    animation: AnimationSpec.none,
    legend: Legend.none,
    marks: [
      TreeMark<String>(
        layout: TreeRadialLayout<String>(levelGap: 121, sizeFun: treeDotSize),
        dataProvider: treeData(libraryTree),
        encoders: [treeDots()],
        edgeStyle: treeStroke,
      ),
    ],
  ),
);
