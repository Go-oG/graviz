import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

void main() {
  const branches = {
    '城市交通': ['公共交通', '慢行', '共享出行'],
    '公共交通': ['轨道交通', '公交'],
    '轨道交通': ['地铁', '有轨电车'],
    '公交': ['快速公交', '社区巴士'],
    '慢行': ['步行', '自行车'],
    '自行车': ['通勤', '休闲'],
    '共享出行': ['共享单车', '分时租车'],
  };
  final tree = Tree<String>()..add(null, branches.keys.first);
  for (final entry in branches.entries) {
    for (final child in entry.value) {
      tree.add(entry.key, child);
    }
  }

  final option = ChartOption.custom(
    legend: Legend.none,
    marks: [
      TreeMark<String>(
        dataProvider: ConstTreeDataProvider(
          tree,
          idGetter: (node) => node.data,
        ),
        layout: TidyTreeLayout<String>.nonLayered(
          direction: Direction.ltr,
          fitMode: TreeFitMode.stretch,
          padding: 40,
          sizeFun: (node) =>
              Size(36 + 18.0 * node.data.length, node.isLeaf ? 34 : 46),
          nodeGap: 22,
          levelGap: 112,
        ),
        defaultShape: const TreeNodeShapeSpec<String>(TreeNodeKind.rounded),
        encoders: [
          styleOf(
            (node) => PaintStyle(
              fillColor: node.isLeaf
                  ? const Color(0xFFE1F6F3)
                  : const Color(0xFFDEEBFF),
              strokeColor: node.isLeaf
                  ? const Color(0xFF169E90)
                  : const Color(0xFF3676D6),
            ),
          ),
        ],
        edgeStyle: (_) => const PaintStyle.stroke(
          strokeColor: Color(0xFF94B2DB),
          strokeWidth: 2,
        ),
        label: DataLabel.fixed<TreeNode<String>>(
          formatter: (node) => node.data,
          position: LabelPosition.center,
          style: LabelStyle.text(color: const Color(0xFF192F4B), fontSize: 15),
        ),
      ),
    ],
  );

  runApp(
    WidgetsApp(
      color: const Color(0xFFFFFFFF),
      debugShowCheckedModeBanner: false,
      builder: (_, _) => ColoredBox(
        color: const Color(0xFFFFFFFF),
        child: SafeArea(
          child: Center(
            child: FittedBox(
              child: SizedBox(width: 780, height: 510, child: Chart(option)),
            ),
          ),
        ),
      ),
    ),
  );
}
