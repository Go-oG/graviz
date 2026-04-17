import '../../../data/flare.dart';
import '../../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Animation, Element;
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import '../../source_code.g.dart';

const _tableau10 = <Color>[
  Color(0xff4e79a7),
  Color(0xfff28e2c),
  Color(0xffe15759),
  Color(0xff76b7b2),
  Color(0xff59a14f),
  Color(0xffedc949),
  Color(0xffaf7aa1),
  Color(0xffff9da7),
  Color(0xff9c755f),
  Color(0xffbab0ab),
];

const _labelStyle = LabelStyle(
  textStyle: TextStyle(color: Color(0xff222222), fontSize: 9, fontFamily: 'NotoSansSC'),
  maxLines: 8,
  direction: AxisDir.horizontal,
);

final _groups = [for (final group in flareData['children'] as List<dynamic>) (group as Map<String, dynamic>)['name'] as String];

final _groupColors = <String, Color>{for (var index = 0; index < _groups.length; index++) _groups[index]: _tableau10[index % _tableau10.length]};

final _tree = _buildTree();

// 迁移自 Mike Bostock 的 https://observablehq.com/@d3/bubble-chart/2
final bubbleChartExample = ExampleItem.of(
  '气泡打包图',
  'assets/previews/relationships/packing/bubble_chart.png',
  sourceCode: exampleSources['relationships/packing/bubble_chart.dart']!,
  builder: (_) => const _BubbleChart(),
);

class _BubbleChart extends StatelessWidget {
  const _BubbleChart();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildLegend(),
        Expanded(
          child: Center(child: AspectRatio(aspectRatio: 1, child: Chart(_chartOption))),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildLegend() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 12,
        runSpacing: 4,
        children: [
          for (final group in _groups)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: _groupColors[group]!.withValues(alpha: 0.7), shape: BoxShape.circle),
                ),
                const SizedBox(width: 4),
                Text(group, style: const TextStyle(fontSize: 10, color: Color(0xff555555))),
              ],
            ),
        ],
      ),
    );
  }
}

final _chartOption = ChartOption(
  marks: [
    TreeMark<_BubbleNode>(
      layout: PackLayout<_BubbleNode>((node) => node.value, paddingFun: (_) => 3),
      dataProvider: ConstTreeDataProvider(_tree, idGetter: (node) => node.data.id),
      label: DataLabel(
        position: (_) => LabelPosition.center,
        style: (_) => _labelStyle,
        text: (element) {
          if (element is! LeafElement) {
            return null;
          }
          final node = element.datum.origin;
          if (node is! TreeNode<_BubbleNode> || node.isRoot) {
            return null;
          }
          final attr = element.attr;
          if (attr is! PackLayoutAttr) {
            return null;
          }
          final lines = [..._splitName(node.data.name), _formatValue(node.data.value)];
          final text = lines.join('\n');
          if (!_fitsCircle(text, attr.r)) {
            return null;
          }
          return LabelData([LabelItem(text)]);
        },
      ),
      encoders: [
        Encoder.of(
          dim: Dim.style,
          accessor: (node, _) {
            if (node.isRoot) {
              return PaintStyle.empty;
            }
            final color = _groupColors[node.data.group] ?? const Color(0xffbab0ab);
            return PaintStyle.fill(fillColor: color.withValues(alpha: 0.7));
          },
        ),
      ],
    ),
  ],
  coord: [CustomCoord()],
  legend: const Legend(show: false),
  toolTip: null,
  interactions: const [],
);

class _BubbleNode {
  final String id;
  final String name;
  final String group;
  final double value;

  const _BubbleNode(this.id, this.name, this.group, this.value);
}

Tree<_BubbleNode> _buildTree() {
  final tree = Tree<_BubbleNode>();
  final root = const _BubbleNode('flare', 'flare', '', 0);
  tree.add(null, root);
  for (final group in flareData['children'] as List<dynamic>) {
    final groupData = group as Map<String, dynamic>;
    final groupName = groupData['name'] as String;
    _addLeaves(tree, root, groupData, groupName, groupName);
  }
  return tree;
}

void _addLeaves(Tree<_BubbleNode> tree, _BubbleNode root, Map<String, dynamic> node, String group, String path) {
  final name = node['name'] as String;
  final id = '$path/$name';
  final children = node['children'] as List<dynamic>?;
  if (children == null) {
    tree.add(root, _BubbleNode(id, name, group, (node['value'] as num).toDouble()));
    return;
  }
  for (final child in children) {
    _addLeaves(tree, root, child as Map<String, dynamic>, group, id);
  }
}

List<String> _splitName(String name) {
  return name.split(RegExp(r'(?=[A-Z][a-z])|\s+')).where((part) => part.isNotEmpty).toList();
}

String _formatValue(num value) {
  final digits = value.round().toString();
  final buffer = StringBuffer();
  for (var index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 == 0) {
      buffer.write(',');
    }
    buffer.write(digits[index]);
  }
  return buffer.toString();
}

bool _fitsCircle(String text, double radius) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: _labelStyle.textStyle),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
  )..layout();
  final width = painter.width;
  final height = painter.height;
  painter.dispose();
  final limit = radius * 2 * 0.92;
  return width <= limit && height <= limit;
}
