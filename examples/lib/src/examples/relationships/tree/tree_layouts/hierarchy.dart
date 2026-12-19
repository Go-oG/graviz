part of '../tree_layouts.dart';

class _TreeDatum {
  final String id;
  final String name;

  _TreeDatum(this.id, this.name);
}

_Diagram _hierarchyDiagram(Map<String, dynamic> data, _LayoutMode mode) {
  final tree = treeFromMap<_TreeDatum>(
    data,
    builder: (name, _, parent) => _TreeDatum('${parent?.id ?? ''}/$name', name),
  )..sort((a, b) => a.data.name.compareTo(b.data.name));
  final root = tree.root!;
  final size = mode.radial ? const Size.square(1200) : Size(1100, tree.leaves.length * 14.0 + 40);
  return (
    size: size,
    nodes: root.descendantCount + 1,
    links: root.descendantCount,
    option: _chartOption(
      TreeMark<_TreeDatum>(
        dataProvider: ConstTreeDataProvider(tree, idGetter: (node) => node.data.id),
        layout: mode.layout(size, root.height),
        clip: false,
        tileCache: false,
        defaultShape: _LabeledNodeSpec(mode.radial),
        edgeStyle: (_) => const PaintStyle.stroke(strokeColor: Color(0xAB6E849E), strokeWidth: 1.5),
      ),
      padding: mode.radial
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: 170, vertical: 12),
    ),
  );
}

// 只调整标签朝向。节点坐标和父子连线均由布局生成。
class _LabeledNodeSpec extends ShapeSpec {
  final bool radial;
  const _LabeledNodeSpec(this.radial) : super(radial ? 'radialTreeLabel' : 'treeLabel');

  @override
  Shape build(MarkView view, ShapeDesc desc) {
    final node = desc.datum!.origin as TreeNode<_TreeDatum>;
    final position = desc.boundary.boxCenter;
    final angle = radial ? (position - view.size.center(Offset.zero)).direction : 0.0;
    final flip = angle.abs() > math.pi / 2;
    return _LabeledNodeShape(
      position,
      node.data.name,
      leaf: node.isLeaf,
      right: node.isLeaf != (radial ? flip : treeDirection(view.mark) == Direction.rtl),
      labelAngle: flip ? angle + math.pi : angle,
    );
  }
}
