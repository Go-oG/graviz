import 'dart:math' as math;

import '../../../data/visit_sequences.dart';
import '../../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Element;
import 'package:graviz/graviz.dart' hide Align, Stack;
import 'package:graviz_tree/graviz_tree.dart';

import '../../source_code.g.dart';

const _colors = {
  'home': Color(0xFF5D85CF),
  'product': Color(0xFF7C6561),
  'search': Color(0xFFDA7847),
  'account': Color(0xFF6FB971),
  'other': Color(0xFF9E70CF),
  'end': Color(0xFFBBBBBB),
};

// 迁移自 Kerry Rodden 的 https://observablehq.com/@kerryrodden/sequences-sunburst
final visitSequenceSunburstExample = ExampleItem.of(
  '访问序列旭日图',
  'assets/previews/relationships/sunburst/visit_sequence_sunburst.png',
  sourceCode: exampleSources['relationships/sunburst/visit_sequence_sunburst.dart']!,
  builder: (_) => const _SequencesSunburst(),
);

class _Visit {
  final String id;
  final String name;
  double value = 0;

  _Visit(this.id, this.name);
}

Tree<_Visit> _buildHierarchy() {
  final tree = Tree<_Visit>();
  final root = _Visit('root', 'root');
  tree.add(null, root);
  final nodes = <String, _Visit>{};

  void addSequence(String sequence, double value) {
    var parent = root;
    var id = '';
    for (final name in sequence.split('-')) {
      id = '$id/$name';
      var child = nodes[id];
      if (child == null) {
        child = _Visit(id, name);
        nodes[id] = child;
        tree.add(parent, child);
      }
      parent = child;
    }
    parent.value += value;
  }

  // 现有数据将第一条记录作为列名，先还原这条记录，再跳过末尾无效行
  final keys = visitSequencesData.first.keys.toList();
  addSequence(keys[1], double.parse(keys[0]));
  for (final row in visitSequencesData) {
    final value = row[keys[0]];
    final sequence = row[keys[1]];
    if (value is num && sequence is String && value > 0) {
      addSequence(sequence, value.toDouble());
    }
  }
  tree.root!.visitAfter((node) {
    node.data.value += node.children.fold(0.0, (sum, child) => sum + child.data.value);
    return VisitResult.continueVisit;
  });
  return tree;
}

class _SequencesSunburst extends StatefulWidget {
  const _SequencesSunburst();

  @override
  State<_SequencesSunburst> createState() => _SequencesSunburstState();
}

class _SequencesSunburstState extends State<_SequencesSunburst> {
  late final ConstTreeDataProvider<_Visit> _provider;
  late final Widget _chart;
  List<TreeNode<_Visit>> _sequence = const [];
  String _percentage = '';

  @override
  void initState() {
    super.initState();
    final tree = _buildHierarchy();
    _provider = ConstTreeDataProvider(tree, idGetter: (node) => node.data.id);
    _chart = Chart(
      ChartOption(
        marks: [
          TreeMapMark<_Visit>(
            dataProvider: _provider,
            transformLayout: _SequenceLayout(),
            onlyDrawLeaf: false,
            animation: AnimationSpec.none,
            encoders: [
              Encoder.of(
                dim: Dim.style,
                fieldName: 'name',
                accessor: (node, _) =>
                    PaintStyle.fill(fillColor: _colors[node.data.name] ?? Colors.transparent),
              ),
            ],
            stateResolver: (states) => states?.contains(NodeState.inactive) == true
                ? const ColorMatrixFilter(
                    ColorFilter.mode(Color.fromRGBO(0, 0, 0, 0.3), BlendMode.dstIn),
                  )
                : null,
          ),
        ],
        coord: [CustomCoord()],
        legend: const Legend(show: false),
        toolTip: null,
        interactions: [_SequenceInteraction(_select)],
      ),
    );
  }

  void _select(TreeNode<_Visit>? node) {
    if (!mounted ||
        (_sequence.isEmpty && node == null) ||
        (_sequence.isNotEmpty && _sequence.last == node)) {
      return;
    }
    final sequence = <TreeNode<_Visit>>[];
    for (var current = node; current != null && !current.isRoot; current = current.parent) {
      sequence.add(current);
    }
    setState(() {
      _sequence = sequence.reversed.toList();
      _percentage = node == null
          ? ''
          : '${(100 * node.data.value / _provider.tree.root!.data.value).toStringAsPrecision(3)}%';
    });
  }

  @override
  void dispose() {
    _provider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 40,
          width: 640,
          child: _sequence.isEmpty
              ? null
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    children: [
                      for (var i = 0; i < _sequence.length; i++)
                        SizedBox(
                          width: 75,
                          height: 30,
                          child: CustomPaint(
                            painter: _BreadcrumbPainter(_colors[_sequence[i].data.name]!, i == 0),
                            child: Center(
                              child: Text(
                                _sequence[i].data.name,
                                style: const TextStyle(color: Colors.white, fontSize: 12),
                              ),
                            ),
                          ),
                        ),
                      SizedBox(width: 80, child: Text(_percentage, textAlign: TextAlign.center)),
                    ],
                  ),
                ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final side = math.min(640.0, math.min(constraints.maxWidth, constraints.maxHeight));
              return Center(
                child: SizedBox.square(
                  dimension: side,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _chart,
                      if (_sequence.isNotEmpty)
                        IgnorePointer(
                          child: Center(
                            child: SizedBox(
                              width: side * 0.35,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _percentage,
                                      style: const TextStyle(
                                        fontSize: 36,
                                        color: Color(0xFF888888),
                                      ),
                                    ),
                                    const Text(
                                      '访问以此序列开始的占比',
                                      style: TextStyle(fontSize: 12, color: Color(0xFF888888)),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

// D3 在半径平方上等分层级，开平方后每层的面积与序列访问数成正比
class _SequenceLayout extends TreeMapLayout<_Visit, ArcLayoutAttr> {
  @override
  bool get canDrillDown => false;

  @override
  bool get supportChildLayout => false;

  @override
  ArcLayoutAttr generateNodeAttr(TreeNode<_Visit> node) => ArcLayoutAttr();

  @override
  void onLayout(
    CoreMarkView view,
    TreeLayoutRuntime<_Visit, ArcLayoutAttr, NoneLayoutAttr> dr,
    LayoutCallback ref,
  ) {
    final root = dr.data.root;
    if (root == null) return;
    final radius = math.min(view.width, view.height) / 2;
    if (radius <= 0) return;
    final levels = root.height + 1;
    final center = Offset(view.width / 2, view.height / 2);

    void partition(TreeNode<_Visit> node, double start, double sweep) {
      final attr = dr[node];
      final visible = !node.isRoot && sweep > 0.001;
      attr
        ..center = center
        ..startAngle = Angle.radians(start - math.pi / 2)
        ..sweepAngle = Angle.radians(visible ? sweep : 0)
        ..ir = visible ? radius * math.sqrt(node.depth / levels) : 0
        ..or = visible ? math.max(0, radius * math.sqrt((node.depth + 1) / levels) - 1) : 0
        ..maxRadius = radius
        ..padAngle = Angle.radians(1 / radius);
      final children = node.children.toList()
        ..sort((a, b) {
          final order = b.data.value.compareTo(a.data.value);
          return order == 0 ? a.indexInParent.compareTo(b.indexInParent) : order;
        });
      var cursor = start;
      for (final child in children) {
        final angle = sweep * child.data.value / node.data.value;
        partition(child, cursor, angle);
        cursor += angle;
      }
    }

    partition(root, 0, math.pi * 2);
  }
}

class _SequenceInteraction extends Interaction {
  final ValueChanged<TreeNode<_Visit>?> onSelect;
  TreeNode<_Visit>? _selected;

  _SequenceInteraction(this.onSelect) : super(events: [TriggerEvent.hover, TriggerEvent.tap]);

  @override
  void onHoverStart(Context c, GestureEvent event) => _handle(c, event.position);

  @override
  void onHoverUpdate(Context c, GestureEvent event) => _handle(c, event.position);

  @override
  void onHoverEnd(Context c, GestureEvent event) => _update(c, null);

  @override
  void onTap(Context c, GestureEvent event) => _handle(c, event.position);

  void _handle(Context c, Offset position) {
    TreeNode<_Visit>? hit;
    for (final view in searchMarkViews(c, position)) {
      final local = view.globalToLocal(position, includeScroll: true);
      for (final element in view.getAllElements().whereType<LeafElement>()) {
        final attr = element.attr;
        final node = element.datum.origin;
        if (attr is! ArcLayoutAttr || attr.or <= 0 || node is! TreeNode<_Visit>) {
          continue;
        }
        final offset = local - attr.center;
        final angle = (math.atan2(offset.dy, offset.dx) - attr.startAngle.radians) % (2 * math.pi);
        // 命中区域延伸到最外圈，让已结束的短序列在外侧空白区域仍可选中
        if (offset.distance >= attr.ir &&
            offset.distance <= attr.maxRadius! &&
            angle <= attr.sweepAngle.radians &&
            (hit == null || node.depth > hit.depth)) {
          hit = node;
        }
      }
    }
    _update(c, hit);
  }

  void _update(Context c, TreeNode<_Visit>? node) {
    if (_selected == node) return;
    _selected = node;
    final ancestors = <TreeNode<_Visit>>{};
    for (var current = node; current != null && !current.isRoot; current = current.parent) {
      ancestors.add(current);
    }
    for (final view in searchAllMarkViews(c)) {
      final dirty = <Rect>[];
      for (final element in view.getAllElements().whereType<LeafElement>()) {
        final changed = node == null || ancestors.contains(element.datum.origin)
            ? element.removeState(NodeState.inactive)
            : element.addState(NodeState.inactive);
        if (changed && element.shape is! EmptyShape) {
          dirty.add(element.shape.boundary.asRect);
        }
      }
      repaintDirty(view, dirty);
    }
    onSelect(node);
  }
}

class _BreadcrumbPainter extends CustomPainter {
  final Color color;
  final bool first;

  _BreadcrumbPainter(this.color, this.first);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..lineTo(size.width, 0)
      ..lineTo(size.width + 10, size.height / 2)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height);
    if (!first) path.lineTo(10, size.height / 2);
    path.close();
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_BreadcrumbPainter oldDelegate) =>
      color != oldDelegate.color || first != oldDelegate.first;
}
