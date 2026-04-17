import '../../../model/base.dart';
import 'package:examples/src/data/asset_tree_data_provider.dart';
import 'package:flutter/widgets.dart' hide Curve;
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import '../../source_code.g.dart';

final treeExample = ExampleItem(
  "树图",
  'assets/previews/relationships/tree/tree.png',
  sourceCode: exampleSources['relationships/tree/tree.dart']!,
  option: _treeOption,
  builder: (_) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: SizedBox(
      width: 800,
      child: SingleChildScrollView(child: SizedBox(height: 1500, child: Chart(_treeOption))),
    ),
  ),
);

final _treeOption = ChartOption(
  animation: AnimationSpec.none,
  padding: const EdgeInsets.fromLTRB(50, 10, 120, 10),
  coord: [CustomCoord()],
  legend: const Legend(show: false),
  toolTip: null,
  interactions: const [],
  gestureConfig: const GestureConfig(enableScroll: false, enableZoom: false),
  marks: [
    TreeMark<TreeDataMap>(
      // 标签延伸到绘图区外，关闭瓦片缓存以保留边缘文字
      clip: false,
      tileCache: false,
      dataProvider: _FlareTreeDataProvider(),
      layout: TreeD3Layout<TreeDataMap>(
        direction: Direction.ltr,
        useNodeSize: false,
        nodeSize: const Size.square(4),
        lineStyle: const _TreeLinkStyle(),
      ),
      edgeStyle: (_) => const PaintStyle.stroke(strokeColor: Color(0xFF999999), strokeWidth: 1),
      encoders: [
        Encoder.of(
          dim: Dim.style,
          fieldName: '',
          accessor: (node, _) => PaintStyle.fill(
            fillColor: node.isLeaf ? const Color(0xFF999999) : const Color(0xFF000000),
          ),
        ),
      ],
      label: DataLabel(
        text: (element) {
          final node = _labelNode(element);
          if (node == null) return null;
          final name = node.data['name'] as String?;
          return LabelData([LabelItem(name == null || name.isEmpty ? '-' : name)]);
        },
        position: (element) => _labelNode(element)?.isLeaf == true
            ? LabelPosition.centerRight
            : LabelPosition.centerLeft,
        offset: (element) => Offset(_labelNode(element)?.isLeaf == true ? 5 : -5, 0),
        style: (element) {
          final leaf = _labelNode(element)?.isLeaf == true;
          return LabelStyle(
            textStyle: TextStyle(
              color: const Color(0xFF000000),
              fontSize: leaf ? 7 : 12,
              fontFamily: 'NotoSansSC',
            ),
            textAlign: leaf ? TextAlign.start : TextAlign.end,
            maxLines: 1,
            decoration: const BoxDecoration(color: Color(0xFFFFFFFF)),
          );
        },
      ),
    ),
  ],
);

TreeNode<TreeDataMap>? _labelNode(MarkElement element) {
  if (element is! LeafElement) return null;
  final node = element.datum.origin;
  return node is TreeNode<TreeDataMap> ? node : null;
}

class _FlareTreeDataProvider extends AssetTreeDataProvider {
  _FlareTreeDataProvider()
    : super(
        'assets/data/antv/flare.json',
        idGetter: (node) =>
            [...node.ancestors.reversed, node].map((node) => node.data['name']).join('/'),
      );

  @override
  Future<Tree<TreeDataMap>> buildTree() async {
    final tree = await super.buildTree();
    // 使用子树累计值排序，让没有 value 字段的分支节点也参与排序
    final values = <TreeNode<TreeDataMap>, double>{};
    tree.sum(mapTreeNodeValue, (node, value) => values[node] = value);
    tree.sort((a, b) => values[a]!.compareTo(values[b]!));
    return tree;
  }
}

class _TreeLinkStyle implements LineStyle {
  const _TreeLinkStyle();

  @override
  List<Curve> apply(List<Offset> points) {
    if (points.length < 2) return const [];
    final start = points.first;
    final end = points.last;
    final middle = (start.dx + end.dx) / 2;
    return [
      Curve(start: start, c1: Offset(middle, start.dy), c2: Offset(middle, end.dy), end: end),
    ];
  }
}
