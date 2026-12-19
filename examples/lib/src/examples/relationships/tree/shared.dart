import 'package:flutter/widgets.dart' show Size, Color, FontWeight, Offset, ValueKey;

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import '../../../model/base.dart';
import 'playground.dart';

export 'playground.dart' show treeDirection;

// 固定示例的设计尺寸，小窗口先展示全图，放大后可拖动查看细节。
class TreeExample<D> extends ExampleItem {
  TreeExample(
    super.title,
    super.imgPath, {
    super.sourceCode,
    required super.option,
    Size size = const Size(960, 640),
    bool dense = false,
  }) : super(
         builder: (_) =>
             TreePlayground<D>(key: ValueKey(imgPath), option: option, size: size, dense: dense),
       );
}

// 示例中的名字各不相同，按父节点在前的顺序列出分支。
ConstTreeDataProvider<String> treeData(Map<String, List<String>> branches) {
  final tree = Tree<String>()..add(null, branches.keys.first);
  for (final entry in branches.entries) {
    for (final child in entry.value) {
      tree.add(entry.key, child);
    }
  }
  return ConstTreeDataProvider(tree, idGetter: (node) => node.data);
}

// 同一棵非等深树用于比较按深度排布和将叶节点对齐这两种效果。
const libraryTree = {
  '图书馆': ['文学', '艺术', '人文', '科学'],
  '文学': ['小说', '诗歌', '散文'],
  '小说': ['推理', '科幻', '历史'],
  '诗歌': ['古诗', '新诗'],
  '艺术': ['绘画', '音乐', '摄影'],
  '绘画': ['油画', '水彩', '素描'],
  '科学': ['物理', '生物', '天文'],
  '物理': ['光学', '力学'],
  '生物': ['植物', '动物', '细菌'],
  '动物': ['鸟类', '鱼类', '昆虫'],
  '人文': ['考古', '地理', '哲学'],
  '地理': ['地图', '游记'],
};

const _palette = [
  Color(0xFF2366B4),
  Color(0xFF00857D),
  Color(0xFF8557B2),
  Color(0xFFBD6031),
  Color(0xFF347B99),
  Color(0xFFAF5279),
];

Color _branchColor(TreeNode<String> node) {
  if (node.isRoot) return const Color(0xFF23405F);
  while (node.depth > 1) {
    node = node.parent!;
  }
  return _palette[node.parent!.children.indexOf(node) % _palette.length];
}

PaintStyle treeStroke(TreeEdge<String, LayoutAttr> edge) {
  final color = _branchColor(edge.to);
  return PaintStyle.stroke(
    strokeColor: Color.lerp(color, const Color(0xFFFFFFFF), 0.22),
    strokeWidth: 2,
  );
}

Size treeDotSize(TreeNode<String> node) {
  if (node.isRoot) return const Size.square(22);
  return Size.square(node.isLeaf ? 10 : 15);
}

Encoder<TreeNode<String>> treeDots() =>
    styleOf((node) => PaintStyle.fill(fillColor: _branchColor(node)), fieldName: 'branch');

Encoder<TreeNode<String>> treeCards() => styleOf((node) {
  final color = _branchColor(node);
  return PaintStyle(
    fillColor: Color.lerp(color, const Color(0xFFFFFFFF), node.isLeaf ? 0.94 : 0.81),
    strokeColor: color,
    strokeWidth: node.isLeaf ? 1.2 : 1.8,
  );
}, fieldName: 'branch');

DataLabel treeNames({bool leavesOnly = false}) {
  LabelPosition position(MarkElement element) {
    if (!leavesOnly) return LabelPosition.center;
    return switch (treeDirection(element.mark)) {
      Direction.rtl => LabelPosition.centerLeft,
      Direction.ltr => LabelPosition.centerRight,
      Direction.btt => LabelPosition.top,
      _ => LabelPosition.bottom,
    };
  }

  final style = LabelStyle.text(
    fontFamily: 'NotoSansSC',
    color: const Color(0xFF192F4B),
    fontWeight: FontWeight.w600,
    fontSize: leavesOnly ? 13 : 15,
  );
  return DataLabel(
    text: (element) {
      if (element is! LeafElement) return null;
      final node = element.datum.origin as TreeNode<String>;
      if (leavesOnly && !node.isLeaf) return null;
      return LabelData([LabelItem(node.data)]);
    },
    position: position,
    offset: (element) => switch (position(element)) {
      LabelPosition.centerRight => const Offset(7, 0),
      LabelPosition.centerLeft => const Offset(-7, 0),
      LabelPosition.bottom => const Offset(0, 4),
      LabelPosition.top => const Offset(0, -4),
      _ => Offset.zero,
    },
    style: (_) => style,
  );
}
