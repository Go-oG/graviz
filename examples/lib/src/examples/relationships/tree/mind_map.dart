import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final mindMapExample = TreeExample<String>(
  '思维导图',
  'assets/previews/relationships/tree/mind_map.png',
  sourceCode: exampleSources['relationships/tree/mind_map.dart']!,
  option: ChartOption.custom(
    animation: AnimationSpec.none,
    legend: Legend.none,
    marks: [
      TreeMark<String>(
        layout: TreeMindMapLayout<String>(
          fitMode: TreeFitMode.stretch,
          nodeSize: const Size(110, 36),
          levelGap: 72,
          nodeGap: 25,
          padding: 40,
        ),
        dataProvider: treeData(const {
          '旅行计划': ['目的地', '交通', '住宿', '行李', '行程', '预算'],
          '目的地': ['古城', '海岸', '山林'],
          '交通': ['高铁', '租车'],
          '住宿': ['民宿', '酒店', '露营', '青旅'],
          '行李': ['证件', '衣物', '相机'],
          '行程': ['博物馆', '徒步'],
          '徒步': ['路线', '装备'],
          '预算': ['车票', '房费', '餐饮'],
        }),
        defaultShape: const TreeNodeShapeSpec<String>(TreeNodeKind.rounded),
        encoders: [treeCards()],
        edgeStyle: treeStroke,
        label: treeNames(),
      ),
    ],
  ),
);
