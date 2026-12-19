import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final dendrogramExample = TreeExample<String>(
  '生态树 · 按深度排列',
  'assets/previews/relationships/tree/dendrogram.png',
  sourceCode: exampleSources['relationships/tree/dendrogram.dart']!,
  option: ChartOption.custom(
    animation: AnimationSpec.none,
    legend: Legend.none,
    marks: [
      TreeMark<String>(
        layout: ClusterLayout<String>(
          direction: Direction.btt,
          alignLeaves: false,
          splitFun: (a, b) => a.parent == b.parent ? 1.0 : 1.35,
          sizeFun: treeDotSize,
          padding: 54,
        ),
        dataProvider: treeData(libraryTree),
        encoders: [treeDots()],
        edgeStyle: treeStroke,
        label: treeNames(leavesOnly: true),
      ),
    ],
  ),
);
