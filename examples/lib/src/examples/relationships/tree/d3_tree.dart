import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final d3TreeExample = TreeExample<String>(
  'D3 整齐树',
  'assets/previews/relationships/tree/d3_tree.png',
  sourceCode: exampleSources['relationships/tree/d3_tree.dart']!,
  option: ChartOption.custom(
    animation: AnimationSpec.none,
    legend: Legend.none,
    marks: [
      TreeMark<String>(
        layout: TidyTreeLayout<String>.uniform(
          fitMode: TreeFitMode.stretch,
          sizeFun: treeDotSize,
          padding: 48,
        ),
        dataProvider: treeData(libraryTree),
        encoders: [treeDots()],
        edgeStyle: treeStroke,
        label: treeNames(leavesOnly: true),
      ),
    ],
  ),
);
