import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final fishboneExample = TreeExample<String>(
  '鱼骨图',
  'assets/previews/relationships/tree/fishbone.png',
  sourceCode: exampleSources['relationships/tree/fishbone.dart']!,
  option: ChartOption.custom(
    animation: AnimationSpec.none,
    legend: Legend.none,
    marks: [
      TreeMark<String>(
        layout: TreeFishboneLayout<String>(
          fitMode: TreeFitMode.stretch,
          nodeSize: const Size(94, 36),
          spineGap: 58,
          ribGap: 116,
          rootToFirstRibGap: 65,
          levelGap: 121,
          nodeGap: 24,
          padding: 40,
        ),
        dataProvider: treeData(const {
          '交付延期': ['需求', '协作', '开发', '资源', '测试', '发布'],
          '需求': ['范围变化', '目标模糊'],
          '协作': ['沟通滞后', '职责不清'],
          '开发': ['技术债', '返工'],
          '资源': ['人员不足', '设备紧缺'],
          '测试': ['环境故障', '缺陷积压'],
          '发布': ['审批延误', '配置错误'],
        }),
        defaultShape: const TreeNodeShapeSpec<String>(TreeNodeKind.rounded),
        encoders: [treeCards()],
        edgeStyle: (_) => const PaintStyle.stroke(strokeColor: Color(0xFF52708C), strokeWidth: 2),
        label: treeNames(),
      ),
    ],
  ),
);
