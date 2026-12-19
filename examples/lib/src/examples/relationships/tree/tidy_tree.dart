import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final tidyTreeExample = TreeExample<String>(
  '紧凑树 · 非分层',
  'assets/previews/relationships/tree/tidy_tree.png',
  sourceCode: exampleSources['relationships/tree/tidy_tree.dart']!,
  option: ChartOption.custom(
    animation: AnimationSpec.none,
    legend: Legend.none,
    marks: [
      TreeMark<String>(
        layout: TidyTreeLayout<String>.nonLayered(
          direction: Direction.ltr,
          fitMode: TreeFitMode.stretch,
          padding: 44,
          sizeFun: (node) => Size(46 + 19.0 * node.data.length, node.isLeaf ? 34 : 46),
          nodeGap: 22,
          levelGap: 112,
        ),
        dataProvider: treeData(const {
          '城市交通': ['公共交通', '慢行', '共享出行'],
          '公共交通': ['轨道交通', '公交'],
          '轨道交通': ['地铁', '有轨电车'],
          '公交': ['快速公交', '社区巴士'],
          '慢行': ['步行', '自行车'],
          '自行车': ['通勤', '休闲'],
          '共享出行': ['共享单车', '分时租车'],
        }),
        defaultShape: const TreeNodeShapeSpec<String>(TreeNodeKind.rounded),
        encoders: [treeCards()],
        edgeStyle: treeStroke,
        label: treeNames(),
      ),
    ],
  ),
);
