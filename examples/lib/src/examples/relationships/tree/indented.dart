import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final indentedTreeExample = TreeExample<String>(
  '缩进树',
  'assets/previews/relationships/tree/indented.png',
  sourceCode: exampleSources['relationships/tree/indented.dart']!,
  option: ChartOption.custom(
    animation: AnimationSpec.none,
    legend: Legend.none,
    marks: [
      TreeMark<String>(
        layout: TreeIndentedLayout<String>(
          direction: Direction.h,
          fitMode: TreeFitMode.stretch,
          nodeSize: const Size(98, 34),
          nodeGap: 36,
          levelGap: 22,
          padding: 36,
        ),
        dataProvider: treeData(const {
          '工作空间': ['项目', '资料', '团队', '归档'],
          '项目': ['客户端', '服务端'],
          '客户端': ['桌面端', '移动端'],
          '资料': ['设计稿', '文档'],
          '文档': ['规范', '指南', '手册'],
          '团队': ['会议', '周报', '成员', '入职'],
          '归档': ['版本'],
          '版本': ['正式版', '测试版'],
        }),
        defaultShape: const TreeNodeShapeSpec<String>(TreeNodeKind.rounded),
        encoders: [treeCards()],
        edgeStyle: (_) => const PaintStyle.stroke(strokeColor: Color(0xFF66839F), strokeWidth: 2),
        label: treeNames(),
      ),
    ],
  ),
);
