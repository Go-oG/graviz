import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final d3DendrogramExample = TreeExample<String>(
  'D3 聚类树 · 叶节点对齐',
  'assets/previews/relationships/tree/d3_dendrogram.png',
  sourceCode: exampleSources['relationships/tree/d3_dendrogram.dart']!,
  option: ChartOption.custom(
    animation: AnimationSpec.none,
    legend: Legend.none,
    padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 20),
    marks: [
      TreeMark<String>(
        clip: false,
        tileCache: false,
        layout: ClusterLayout<String>(
          direction: Direction.ltr,
          sizeFun: treeDotSize,
          padding: 24,
          splitFun: (a, b) => a.parent == b.parent ? 1.0 : 1.35,
        ),
        dataProvider: treeData(libraryTree),
        encoders: [treeDots()],
        edgeStyle: treeStroke,
        label: treeNames(leavesOnly: true),
      ),
    ],
  ),
);
