import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final compactTreeExample = TreeExample<String>(
  '紧凑树 · 分层',
  'assets/previews/relationships/tree/compact_tree.png',
  sourceCode: exampleSources['relationships/tree/compact_tree.dart']!,
  option: ChartOption.custom(
    animation: AnimationSpec.none,
    legend: Legend.none,
    marks: [
      TreeMark<String>(
        layout: TidyTreeLayout<String>.layered(
          fitMode: TreeFitMode.stretch,
          nodeSize: const Size(104, 40),
          nodeGap: 30,
          levelGap: 118,
          padding: 44,
        ),
        dataProvider: treeData(const {
          '研发中心': ['产品组', '工程组', '设计组'],
          '产品组': ['调研', '运营'],
          '工程组': ['前端', '后端', '测试'],
          '设计组': ['交互', '视觉'],
          '前端': ['网页端', '移动端'],
          '后端': ['服务', '数据'],
        }),
        defaultShape: const TreeNodeShapeSpec<String>(TreeNodeKind.rounded),
        encoders: [treeCards()],
        edgeStyle: (_) => const PaintStyle.stroke(strokeColor: Color(0xFF66839F), strokeWidth: 2),
        label: treeNames(),
      ),
    ],
  ),
);
