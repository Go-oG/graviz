import 'package:examples/src/data/asset_tree_data_provider.dart';
import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final treeExample = TreeExample<TreeDataMap>(
  "树图",
  'assets/previews/relationships/tree/tree.png',
  sourceCode: exampleSources['relationships/tree/tree.dart']!,
  option: _treeOption,
  size: const Size(1960, 1580),
  dense: true,
);

final _treeOption = ChartOption(
  animation: AnimationSpec.none,
  padding: const EdgeInsets.symmetric(horizontal: 168, vertical: 48),
  coord: [CustomCoord()],
  legend: Legend.none,
  toolTip: null,
  interactions: Interactions.none,
  gestureConfig: const GestureConfig(enableScroll: false, enableZoom: false),
  marks: [
    TreeMark<TreeDataMap>(
      // 标签延伸到绘图区外，关闭瓦片缓存以保留边缘文字
      clip: false,
      tileCache: false,
      dataProvider: _FlareTreeDataProvider(),
      layout: TidyTreeLayout<TreeDataMap>.uniform(
        direction: Direction.ltr,
        fitMode: TreeFitMode.stretch,
        nodeSize: const Size.square(6),
      ),
      edgeStyle: (_) => const PaintStyle.stroke(strokeColor: Color(0xFF8297B5), strokeWidth: 1.8),
      encoders: [
        styleOf(
          (node) => PaintStyle.fill(
            fillColor: node.isLeaf ? const Color(0xFF258B84) : const Color(0xFF193655),
          ),
          fieldName: '',
        ),
      ],
      label: DataLabel(
        text: (element) {
          final node = _labelNode(element);
          if (node == null) return null;
          final name = node.data['name'] as String?;
          return LabelData([LabelItem(name == null || name.isEmpty ? '-' : name)]);
        },
        position: (element) =>
            _labelOnRight(element) ? LabelPosition.centerRight : LabelPosition.centerLeft,
        offset: (element) => Offset(_labelOnRight(element) ? 5 : -5, 0),
        style: (element) {
          final leaf = _labelNode(element)?.isLeaf == true;
          return LabelStyle(
            textStyle: TextStyle(
              color: const Color(0xFF000000),
              fontSize: leaf ? 7 : 12,
              fontFamily: 'NotoSansSC',
            ),
            textAlign: _labelOnRight(element) ? TextAlign.start : TextAlign.end,
            maxLines: 1,
            decoration: const BoxDecoration(color: Color(0xFFFFFFFF)),
          );
        },
      ),
    ),
  ],
);

bool _labelOnRight(MarkElement element) =>
    (_labelNode(element)?.isLeaf == true) != (treeDirection(element.mark) == Direction.rtl);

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
