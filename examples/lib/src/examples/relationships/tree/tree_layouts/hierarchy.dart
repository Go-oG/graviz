part of '../tree_layouts.dart';

class _TreeDatum {
  final String id;
  final String name;

  _TreeDatum(this.id, this.name);
}

_Diagram _hierarchyDiagram(Map<String, dynamic> data, _LayoutMode mode) {
  final tree = Tree<_TreeDatum>();
  void add(Map<String, dynamic> row, [_TreeDatum? parent]) {
    final name = row['name'] as String;
    final item = _TreeDatum('${parent?.id ?? ''}/$name', name);
    tree.add(parent, item);
    final children = (row['children'] as List? ?? []).cast<Map<String, dynamic>>().toList()
      ..sort((a, b) => (a['name'] as String).compareTo(b['name'] as String));
    for (final child in children) {
      add(child, item);
    }
  }

  add(data);
  final size = mode.radial ? Size.square(mode == _LayoutMode.radialCluster ? 1152 : 928) : Size(1100, tree.leaves.length * 14.0 + 40);
  final layout = _HierarchyLayout(mode);
  return (
    size: size,
    nodes: tree.root!.descendantCount + 1,
    links: tree.root!.descendantCount,
    option: _chartOption(
      TreeMark<_TreeDatum>(
        dataProvider: ConstTreeDataProvider(tree, idGetter: (node) => node.data.id),
        layout: layout,
        animation: AnimationSpec.none,
        edgeStyle: (_) => const PaintStyle.stroke(strokeColor: Color(0x66555555), strokeWidth: 1.5),
        encoders: [
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.fill(fillColor: Color(0xFF555555)),
          ),
        ],
      ),
    ),
  );
}

class _TreeNodeAttr extends Rect2LayoutAttr {
  final TreeNode<_TreeDatum> node;
  double theta = 0;
  double radius = 0;
  bool radial = false;

  _TreeNodeAttr(this.node) : super(width: 5, height: 5);

  @override
  Shape toShape(MarkView view, MarkElement element, ShapeSpec type, LineStyle lineStyle, List<double> dash) {
    final right = radial ? (theta < math.pi) == node.isLeaf : node.isLeaf;
    final rotation = radial ? theta - math.pi / 2 + (theta >= math.pi ? math.pi : 0) : 0.0;
    return _LabeledNodeShape(Offset(x, y), node.data.name, leaf: node.isLeaf, right: right, labelAngle: rotation);
  }
}

class _TreeCurveAttr extends LineLayoutAttr {
  Path path = Path();

  @override
  Shape toShape(MarkView view, MarkElement element, ShapeSpec type, LineStyle lineStyle, List<double> dash) => PathShape(path, false);
}

class _HierarchyLayout extends RectTreeLayout<_TreeDatum> {
  final _LayoutMode mode;

  _HierarchyLayout(this.mode);

  @override
  bool get canDrillDown => false;

  @override
  bool get supportChildLayout => false;

  @override
  Rect2LayoutAttr generateNodeAttr(TreeNode<_TreeDatum> node) => _TreeNodeAttr(node);

  @override
  LineLayoutAttr generateEdgeAttr(TreeNode<_TreeDatum> from, TreeNode<_TreeDatum> to) => _TreeCurveAttr();

  double separation(TreeNode<_TreeDatum> a, TreeNode<_TreeDatum> b) => (a.parent == b.parent ? 1.0 : 2.0) / (mode.radial ? a.depth : 1);

  @override
  void onLayout(CoreMarkView view, TreeLayoutRuntime<_TreeDatum, Rect2LayoutAttr, LineLayoutAttr> dr, LayoutCallback ref) {
    final root = dr.data.root!;
    final nodes = dr.unmodifiedVertices;
    if (mode.clustered) {
      TreeNode<_TreeDatum>? previous;
      var cursor = 0.0;
      root.visitAfter((node) {
        final attr = dr[node];
        if (node.isLeaf) {
          if (previous != null) cursor += separation(node, previous!);
          attr.x = cursor;
          attr.y = 0;
          previous = node;
        } else {
          attr.x = node.children.fold(0.0, (sum, child) => sum + dr[child].x) / node.childCount;
          attr.y = 1 + node.children.map((child) => dr[child].y).reduce(math.max);
        }
        return VisitResult.continueVisit;
      });
      final height = dr[root].y;
      for (final node in nodes) {
        dr[node].y = height - dr[node].y;
      }
    } else {
      // 复用项目内 Buchheim 整齐树算法，先得到单位坐标再按 D3 的 size 规则映射
      TreeD3Layout<_TreeDatum>(fitMode: TreeFitMode.none, useNodeSize: true, nodeGap: 1, levelGap: 1, splitFun: separation).onLayout(view, dr, ref);
    }
    final minX = nodes.map((node) => dr[node].x).reduce(math.min);
    final maxX = nodes.map((node) => dr[node].x).reduce(math.max);
    final maxY = nodes.map((node) => dr[node].y).reduce(math.max);
    final first = root.leafLeft();
    final last = root.leafRight();
    final margin = separation(first, last) / 2;
    final endMargin = mode.clustered ? separation(last, first) / 2 : margin;
    final center = Offset(view.width / 2, view.height * (mode == _LayoutMode.radialCluster ? 0.54 : 0.59));
    final radius = view.width / 2 - (mode == _LayoutMode.radialCluster ? 80 : 30);
    for (final node in nodes) {
      final attr = dr[node] as _TreeNodeAttr;
      if (mode.radial) {
        attr.theta = (attr.x - minX + margin) / (maxX - minX + margin + endMargin) * math.pi * 2;
        attr.radius = attr.y / maxY * radius;
        attr.radial = true;
        attr.x = center.dx + math.sin(attr.theta) * attr.radius;
        attr.y = center.dy - math.cos(attr.theta) * attr.radius;
      } else {
        final breadth = attr.x;
        final depth = attr.y;
        attr.x = 60 + depth / maxY * (view.width - 230);
        attr.y = 20 + (breadth - minX) / (maxX - minX) * (view.height - 40);
      }
    }
    for (final node in nodes) {
      for (final child in node.children) {
        final a = dr[node] as _TreeNodeAttr;
        final b = dr[child] as _TreeNodeAttr;
        final path = Path()..moveTo(a.x, a.y);
        if (mode.radial) {
          final middle = (a.radius + b.radius) / 2;
          path.cubicTo(
            center.dx + math.sin(a.theta) * middle,
            center.dy - math.cos(a.theta) * middle,
            center.dx + math.sin(b.theta) * middle,
            center.dy - math.cos(b.theta) * middle,
            b.x,
            b.y,
          );
        } else {
          final middle = (a.x + b.x) / 2;
          path.cubicTo(middle, a.y, middle, b.y, b.x, b.y);
        }
        (dr.edgeAttrOf(node, child) as _TreeCurveAttr).path = path;
      }
    }
  }
}
