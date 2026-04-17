import 'dart:math' as math;

import '../../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart' hide Stack;

import '../../source_code.g.dart';
import '../shared/algorithm_chart.dart';
import '../shared/algorithm_scene.dart';

const _insertValues = [50, 30, 70, 20, 40, 10, 5, 60, 80, 25, 15, 27, 65];

final _steps = _buildAvlSteps();

final avlTreeExample = ExampleItem.of(
  'AVL 平衡树',
  'assets/previews/algorithms/structure/avl_tree.png',
  sourceCode: exampleSources['algorithms/structure/avl_tree.dart']!,
  builder: (_) => AlgorithmScene(
    stepCount: _steps.length,
    stepDuration: const Duration(milliseconds: 780),
    accentColor: AlgoColors.purple,
    stepBuilder: (context, step) => _AvlView(step: _steps[step]),
  ),
);

class AvlNodeView {
  final int value;
  final int height;
  final AvlNodeView? left;
  final AvlNodeView? right;

  const AvlNodeView(this.value, this.height, this.left, this.right);
}

class AvlStep {
  final AvlNodeView? root;
  final int? inserted;
  final int? pivot;
  final String note;

  const AvlStep({
    required this.root,
    this.inserted,
    this.pivot,
    required this.note,
  });
}

class _AvlView extends StatelessWidget {
  final AvlStep step;

  const _AvlView({required this.step});

  @override
  Widget build(BuildContext context) {
    final layout = _TreeLayout.of(step.root);
    return AlgoStage(
      header: AlgoHeader(
        note: step.note,
        detail: 'AVL 树 · 插入后自底向上检查平衡因子，失衡时通过旋转恢复 |bf| ≤ 1',
        legend: const [
          AlgoLegendChip(AlgoColors.amber, '新插入'),
          AlgoLegendChip(AlgoColors.red, '旋转支点'),
          AlgoLegendChip(AlgoColors.faint, '节点高度'),
        ],
      ),
      child: AlgoCanvasFrame(
        padding: const EdgeInsets.all(10),
        child: _TreeCanvas(step: step, layout: layout),
      ),
    );
  }
}

class _TreeLayout {
  final Map<int, Offset> positions;
  final Map<int, int> heights;
  final List<(int, int)> edges;
  final int count;

  _TreeLayout({
    required this.positions,
    required this.heights,
    required this.edges,
    required this.count,
  });

  static _TreeLayout of(AvlNodeView? root) {
    final ordered = <AvlNodeView>[];
    final depth = <int, int>{};
    void walk(AvlNodeView? node, int level) {
      if (node == null) return;
      walk(node.left, level + 1);
      ordered.add(node);
      depth[node.value] = level;
      walk(node.right, level + 1);
    }

    walk(root, 0);
    final maxDepth = depth.values.fold(0, math.max);
    final positions = <int, Offset>{};
    for (var index = 0; index < ordered.length; index++) {
      final x = ordered.length == 1
          ? 0.5
          : 0.07 + 0.86 * index / (ordered.length - 1);
      final y = maxDepth == 0
          ? 0.14
          : 0.10 + 0.72 * depth[ordered[index].value]! / maxDepth;
      positions[ordered[index].value] = Offset(x, y);
    }

    final edges = <(int, int)>[];
    void collect(AvlNodeView? node) {
      if (node == null) return;
      if (node.left != null) edges.add((node.value, node.left!.value));
      if (node.right != null) edges.add((node.value, node.right!.value));
      collect(node.left);
      collect(node.right);
    }

    collect(root);
    return _TreeLayout(
      positions: positions,
      heights: {for (final node in ordered) node.value: node.height},
      edges: edges,
      count: ordered.length,
    );
  }
}

class _TreeCanvas extends StatelessWidget {
  final AvlStep step;
  final _TreeLayout layout;

  const _TreeCanvas({required this.step, required this.layout});

  @override
  Widget build(BuildContext context) {
    final nodes = <AlgoRow>[];
    for (final entry in layout.positions.entries) {
      final value = entry.key;
      final inserted = step.inserted == value;
      final pivot = step.pivot == value;
      nodes.add({
        'id': '$value',
        'x': entry.value.dx,
        'y': 1 - entry.value.dy,
        'text': '$value',
        'height': 'h${layout.heights[value] ?? 1}',
        'color': inserted
            ? const Color(0xffb45309)
            : pivot
            ? const Color(0xffb91c1c)
            : const Color(0xff334155),
        'style': PaintStyle(
          fillColor: inserted
              ? AlgoColors.amberSoft
              : pivot
              ? AlgoColors.redSoft
              : Colors.white,
          strokeColor: inserted
              ? AlgoColors.amber
              : pivot
              ? AlgoColors.red
              : const Color(0xff94a3b8),
          strokeWidth: 2,
        ),
      });
    }
    return AlgoChart(
      data: {
        'nodes': nodes,
        'edges': [
          for (final (parent, child) in layout.edges)
            {
              'id': '$parent-$child',
              'x': [layout.positions[parent]!.dx, layout.positions[child]!.dx],
              'y': [
                1 - layout.positions[parent]!.dy,
                1 - layout.positions[child]!.dy,
              ],
            },
        ],
      },
      optionBuilder: (providers) => algoChartOption([
        LinkMark<AlgoRow>(
          id: 'edges',
          dataProvider: providers['edges']!,
          animation: algoUpdateAnimation,
          encoders: [
            ...algoXY(),
            Encoder.valueOf(
              dim: Dim.style,
              value: const PaintStyle.stroke(
                strokeColor: Color(0xffcbd5e1),
                strokeWidth: 2,
                strokeCap: StrokeCap.round,
              ),
            ),
          ],
        ),
        PointMark<AlgoRow>(
          id: 'nodes',
          dataProvider: providers['nodes']!,
          animation: algoUpdateAnimation,
          expectedStyleType: StyleType.both,
          encoders: [
            ...algoXY(),
            Encoder.valueOf(dim: Dim.width, value: 40),
            Encoder.valueOf(dim: Dim.height, value: 40),
            Encoder.of(dim: Dim.style, accessor: (row, _) => row['style']),
          ],
        ),
        TextMark<AlgoRow>(
          id: 'values',
          dataProvider: providers['nodes']!,
          animation: algoUpdateAnimation,
          encoders: [
            ...algoXY(),
            Encoder.of(dim: Dim.label, accessor: (row, _) => row['text']),
          ],
          align: (_, _) => Alignment.center,
          style: (row, _) => LabelStyle(
            textStyle: TextStyle(
              fontFamily: 'NotoSansSC',
              color: row['color'] as Color,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        TextMark<AlgoRow>(
          id: 'heights',
          dataProvider: providers['nodes']!,
          animation: algoUpdateAnimation,
          encoders: [
            ...algoXY(),
            Encoder.of(dim: Dim.label, accessor: (row, _) => row['height']),
          ],
          align: (_, _) => Alignment.center,
          offset: (_, _) => const Offset(0, 28),
          style: (_, _) => const LabelStyle(
            textStyle: TextStyle(
              fontFamily: 'NotoSansSC',
              color: AlgoColors.faint,
              fontSize: 8.5,
            ),
          ),
        ),
      ], padding: const EdgeInsets.all(26)),
    );
  }
}

class _AvlNode {
  _AvlNode(this.value);

  final int value;
  _AvlNode? left;
  _AvlNode? right;
  _AvlNode? parent;
  int height = 1;
}

class _AvlBuilder {
  _AvlNode? root;
  final List<AvlStep> steps = [];

  int _heightOf(_AvlNode? node) => node?.height ?? 0;

  int _balanceOf(_AvlNode node) => _heightOf(node.left) - _heightOf(node.right);

  void _refresh(_AvlNode node) {
    node.height = math.max(_heightOf(node.left), _heightOf(node.right)) + 1;
  }

  void _refreshAll(_AvlNode? node) {
    if (node == null) return;
    _refreshAll(node.left);
    _refreshAll(node.right);
    _refresh(node);
  }

  AvlNodeView? _snapshotOf(_AvlNode? node) {
    if (node == null) return null;
    return AvlNodeView(
      node.value,
      node.height,
      _snapshotOf(node.left),
      _snapshotOf(node.right),
    );
  }

  AvlNodeView? _snapshot() {
    _refreshAll(root);
    return _snapshotOf(root);
  }

  _AvlNode _rotateRight(_AvlNode y) {
    final x = y.left!;
    final parent = y.parent;
    final moved = x.right;
    x.right = y;
    y.parent = x;
    y.left = moved;
    if (moved != null) moved.parent = y;
    x.parent = parent;
    if (parent == null) {
      root = x;
    } else if (identical(parent.left, y)) {
      parent.left = x;
    } else {
      parent.right = x;
    }
    _refresh(y);
    _refresh(x);
    return x;
  }

  _AvlNode _rotateLeft(_AvlNode x) {
    final y = x.right!;
    final parent = x.parent;
    final moved = y.left;
    y.left = x;
    x.parent = y;
    x.right = moved;
    if (moved != null) moved.parent = x;
    y.parent = parent;
    if (parent == null) {
      root = y;
    } else if (identical(parent.left, x)) {
      parent.left = y;
    } else {
      parent.right = y;
    }
    _refresh(x);
    _refresh(y);
    return y;
  }

  _AvlNode _insertBst(int value) {
    final node = _AvlNode(value);
    if (root == null) {
      root = node;
      return node;
    }
    var current = root!;
    while (true) {
      if (value < current.value) {
        if (current.left == null) {
          current.left = node;
          node.parent = current;
          return node;
        }
        current = current.left!;
      } else {
        if (current.right == null) {
          current.right = node;
          node.parent = current;
          return node;
        }
        current = current.right!;
      }
    }
  }

  void insert(int value) {
    final node = _insertBst(value);
    for (
      var ancestor = node.parent;
      ancestor != null;
      ancestor = ancestor.parent
    ) {
      _refresh(ancestor);
    }
    steps.add(
      AvlStep(
        root: _snapshot(),
        inserted: value,
        note: '插入 $value，沿父链向上检查平衡因子',
      ),
    );

    var current = node.parent;
    while (current != null) {
      _refresh(current);
      final balance = _balanceOf(current);
      if (balance > 1) {
        final pivotValue = current.value;
        steps.add(
          AvlStep(
            root: _snapshot(),
            pivot: pivotValue,
            note: '节点 $pivotValue 的平衡因子为 $balance，左重失衡',
          ),
        );
        if (_balanceOf(current.left!) < 0) {
          final inner = current.left!;
          _rotateLeft(inner);
          steps.add(
            AvlStep(
              root: _snapshot(),
              pivot: inner.value,
              note: '双旋第一步：对 ${inner.value} 左旋，转为左左型',
            ),
          );
        }
        final rotated = _rotateRight(current);
        steps.add(
          AvlStep(
            root: _snapshot(),
            pivot: pivotValue,
            note: '对 $pivotValue 右旋完成，恢复平衡',
          ),
        );
        current = rotated.parent;
        continue;
      }
      if (balance < -1) {
        final pivotValue = current.value;
        steps.add(
          AvlStep(
            root: _snapshot(),
            pivot: pivotValue,
            note: '节点 $pivotValue 的平衡因子为 $balance，右重失衡',
          ),
        );
        if (_balanceOf(current.right!) > 0) {
          final inner = current.right!;
          _rotateRight(inner);
          steps.add(
            AvlStep(
              root: _snapshot(),
              pivot: inner.value,
              note: '双旋第一步：对 ${inner.value} 右旋，转为右右型',
            ),
          );
        }
        final rotated = _rotateLeft(current);
        steps.add(
          AvlStep(
            root: _snapshot(),
            pivot: pivotValue,
            note: '对 $pivotValue 左旋完成，恢复平衡',
          ),
        );
        current = rotated.parent;
        continue;
      }
      current = current.parent;
    }
  }
}

List<AvlStep> _buildAvlSteps() {
  final builder = _AvlBuilder();
  builder.steps.add(const AvlStep(root: null, note: '初始为空树，依次插入节点并保持平衡'));
  for (final value in _insertValues) {
    builder.insert(value);
  }
  return builder.steps;
}
