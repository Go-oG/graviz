import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide isTrue;
import 'package:graviz_tree/graviz_tree.dart';

void main() {
  test('Tree 和 Cluster 与 D3 3.1.2 不对称树参考结果一致', () {
    final fixture = jsonDecode(File('test/fixtures/d3_hierarchy_3_1_2.json').readAsStringSync()) as Map;
    final parents = fixture['parents'] as List;
    final tree = Tree<String>();
    for (var i = 0; i < parents.length; i++) {
      tree.add(parents[i] == -1 ? null : '${parents[i]}', '$i');
    }
    for (final key in ['tree', 'cluster']) {
      final RectTreeLayout<String> layout = key == 'tree'
          ? TidyTreeLayout<String>.uniform(fitMode: TreeFitMode.none, nodeGap: 1, levelGap: 1)
          : ClusterLayout<String>();
      final rt = runtime(tree, layout);
      layout.onLayout(view(rt, const Size(200, 100)), rt, callback());
      final expected = fixture[key] as List;
      final minX = key == 'tree' ? expected.map((n) => (n[1] as num).toDouble()).reduce(math.min) : 0.0;
      for (final n in expected) {
        final a = rt[tree.getNode('${n[0]}')!];
        expect(a.x, closeTo((n[1] as num) - minX, 1e-8));
        expect(a.y, closeTo(n[2] as num, 1e-8));
      }
    }
  });

  test('六种 Treemap 与 D3 3.1.2 参考分块一致', () {
    final fixture = jsonDecode(File('test/fixtures/d3_hierarchy_3_1_2.json').readAsStringSync()) as Map;
    final weights = fixture['weights'] as List;
    final tiles = <String, RectTreeMapChildLayout<String>>{
      'binary': const BinaryLayout(sort: null),
      'dice': const DiceLayout(),
      'slice': const SliceLayout(),
      'sliceDice': const SliceDiceLayout(),
      'square': const SquareLayout(sort: null),
      'resquare': const ResquareLayout(),
    };
    for (final entry in tiles.entries) {
      final tree = star(weights.length);
      final layout = RectTreeMapLayout<String>(
        layout: entry.value,
        round: false,
        valueFun: (n) => n.isLeaf ? (weights[int.parse(n.data)] as num).toDouble() : 0,
      );
      final rt = runtime(tree, layout);
      layout.onLayout(view(rt, const Size(200, 100)), rt, callback());
      final expected = fixture['tiles'][entry.key] as List;
      for (var i = 0; i < weights.length; i++) {
        if (weights[i] == 0) {
          expect(rt[tree.getNode('$i')!].width * rt[tree.getNode('$i')!].height, 0);
          continue;
        }
        final r = (expected[i] as List).cast<num>();
        expectRect(
          rect(rt[tree.getNode('$i')!]),
          Rect.fromLTRB(r[0].toDouble(), r[1].toDouble(), r[2].toDouble(), r[3].toDouble()),
        );
      }
    }
  });
  test('Squarify 对权重单位和画布等比缩放保持不变', () {
    List<Rect> run(double factor, double size) {
      final tree = star(8);
      final layout = RectTreeMapLayout<String>(
        layout: const SquareLayout(sort: null),
        round: false,
        valueFun: (n) => n.isLeaf ? (8 - int.parse(n.data)) * factor : 0,
      );
      final rt = runtime(tree, layout);
      layout.onLayout(view(rt, Size(size, size)), rt, callback());
      return [
        for (final n in tree.root!.children)
          Rect.fromLTRB(rt[n].left / size, rt[n].top / size, rt[n].right / size, rt[n].bottom / size),
      ];
    }

    final expected = run(1, 100);
    for (final (factor, size) in [(1.0, 1.0), (1000.0, 100.0), (1e-12, 100.0)]) {
      final actual = run(factor, size);
      for (var i = 0; i < expected.length; i++) {
        expectRect(actual[i], expected[i]);
      }
    }
  });

  test('Squarify 等权重四节点生成四个正方形', () {
    final tree = star(4);
    final layout = RectTreeMapLayout<String>(layout: const SquareLayout(ratio: 1), valueFun: (_) => 1, round: false);
    final rt = runtime(tree, layout);
    layout.onLayout(view(rt), rt, callback());
    for (final n in tree.root!.children) {
      expect(rt[n].width, closeTo(50, 1e-8));
      expect(rt[n].height, closeTo(50, 1e-8));
    }
  });

  test('Resquare 共享同一布局的两个图表分别保存各自首帧的行方向', () {
    final tree = star(8);
    double value(TreeNode<String> n) => n.isLeaf ? (8 - int.parse(n.data)).toDouble() : 0;
    final layout = RectTreeMapLayout<String>(layout: const ResquareLayout(), valueFun: value, round: false);
    final reference = RectTreeMapLayout<String>(layout: const SquareLayout(), valueFun: value, round: false);
    final a = runtime(tree, layout), b = runtime(tree, layout), expected = runtime(tree, reference);
    const wide = Size(500, 100), tall = Size(100, 500);
    layout.onLayout(view(a, wide), a, callback());
    layout.onLayout(view(b, tall), b, callback());
    reference.onLayout(view(expected, tall), expected, callback());
    for (final child in tree.root!.children) {
      expectRect(rect(b[child]), rect(expected[child]));
    }
    layout.onLayout(view(a, wide), a, callback());
    reference.onLayout(view(expected, wide), expected, callback());
    for (final child in tree.root!.children) {
      expectRect(rect(a[child]), rect(expected[child]));
    }
  });

  test('Resquare 首次布局与 Squarify 一致且缩放后保留每行方向', () {
    final tree = star(8);
    double value(TreeNode<String> n) => n.isLeaf ? (8 - int.parse(n.data)).toDouble() : 0;
    final square = RectTreeMapLayout<String>(layout: const SquareLayout(), valueFun: value, round: false);
    final resquare = RectTreeMapLayout<String>(layout: const ResquareLayout(), valueFun: value, round: false);
    final a = runtime(tree, square), b = runtime(tree, resquare);
    square.onLayout(view(a), a, callback());
    resquare.onLayout(view(b), b, callback());
    final before = [for (final n in tree.root!.children) rect(a[n])];
    for (var i = 0; i < before.length; i++) {
      expectRect(rect(b[tree.root!.children[i]]), before[i]);
    }
    resquare.onLayout(view(b, const Size(200, 200)), b, callback());
    for (var i = 0; i < before.length; i++) {
      final r = rect(b[tree.root!.children[i]]);
      expectRect(Rect.fromLTRB(r.left / 2, r.top / 2, r.right / 2, r.bottom / 2), before[i]);
    }
  });

  for (final tile in <RectTreeMapChildLayout<String>>[
    const BinaryLayout(),
    const DiceLayout(),
    const SliceLayout(),
    const SliceDiceLayout(),
    const SquareLayout(),
    const ResquareLayout(),
  ]) {
    test('${tile.runtimeType} 面积比例、非重叠与父区域保持正确', () {
      final tree = star(12);
      final layout = RectTreeMapLayout<String>(
        layout: tile,
        round: false,
        valueFun: (n) => n.isLeaf ? int.parse(n.data).toDouble() : 0,
      );
      final rt = runtime(tree, layout);
      layout.onLayout(view(rt, const Size(320, 180)), rt, callback());
      final children = tree.root!.children;
      expectRect(rect(rt[tree.root!]), const Rect.fromLTWH(0, 0, 320, 180));
      for (var i = 0; i < children.length; i++) {
        final a = rt[children[i]];
        expect(a.width * a.height, closeTo(320 * 180 * int.parse(children[i].data) / 66, 1e-7));
        for (var j = i + 1; j < children.length; j++) {
          final b = rt[children[j]];
          final overlap = rect(a).intersect(rect(b));
          expect(overlap.width > 1e-8 && overlap.height > 1e-8, isFalse);
        }
      }
    });
  }

  test('Treemap 内间距不叠加外边距且 Binary 不改变父矩形', () {
    for (final tile in <RectTreeMapChildLayout<String>>[const BinaryLayout(), const DiceLayout()]) {
      final tree = star(1);
      final layout = RectTreeMapLayout<String>(
        layout: tile,
        valueFun: (_) => 1,
        round: false,
        paddingInner: (_) => 8,
        paddingLeft: (_) => 10,
        paddingRight: (_) => 10,
        paddingTop: (_) => 10,
        paddingBottom: (_) => 10,
      );
      final rt = runtime(tree, layout);
      layout.onLayout(view(rt), rt, callback());
      expectRect(rect(rt[tree.root!]), const Rect.fromLTWH(0, 0, 100, 100));
      expectRect(rect(rt[tree.root!.children.single]), const Rect.fromLTWH(10, 10, 80, 80));
    }
  });

  test('Treemap 完成布局后统一取整四条边', () {
    final tree = star(3);
    final layout = RectTreeMapLayout<String>(layout: const DiceLayout(), valueFun: (_) => 1);
    final rt = runtime(tree, layout);
    layout.onLayout(view(rt, const Size(100.5, 80.5)), rt, callback());
    final children = tree.root!.children;
    expect(rt[children[0]].right, rt[children[1]].left);
    expect(rt[children[1]].right, rt[children[2]].left);
    expect(rt[tree.root!].right, 101);
    expect(rt[children.last].right, 101);
    expect(rt[children.last].bottom, 81);
  });

  test('Flame 过滤小矩形时保留位置与份额', () {
    final tree = star(3);
    final layout = FlameLayout<String>(
      isFlame: false,
      minRectWidth: 1,
      valueFun: (n) => n.data == '0'
          ? 0.5
          : n.data == '1'
          ? 49.5
          : n.data == '2'
          ? 50
          : 0,
    );
    final rt = runtime(tree, layout);
    layout.onLayout(view(rt), rt, callback());
    expect(rt[tree.getNode('0')!].width, 0);
    expect(rt[tree.getNode('1')!].left, closeTo(0.5, 1e-9));
    expect(rt[tree.getNode('1')!].width, closeTo(49.5, 1e-9));
    expect(rt[tree.getNode('2')!].width, closeTo(50, 1e-9));
  });

  test('Sunburst 为根和后代分配独立同心层', () {
    final tree = chain(3);
    final layout = SunburstLayout<String>(valueFun: (_) => 1, radius: const [Num.fixed(0), Num.fixed(90)]);
    final rt = runtime(tree, layout);
    layout.onLayout(view(rt, const Size(200, 200)), rt, callback());
    for (var i = 0; i < 3; i++) {
      final a = rt[tree.getNode('$i')!];
      expect(a.ir, closeTo(i * 30, 1e-9));
      expect(a.or, closeTo((i + 1) * 30, 1e-9));
      expect(a.sweepAngle.radians, closeTo(math.pi * 2, 1e-9));
    }
    layout.onLayoutChildren(view(rt), rt, callback(), tree.getNode('1')!, false);
    final child = rt[tree.getNode('2')!];
    expect(child.ir, closeTo(45, 1e-9));
    expect(child.or, closeTo(90, 1e-9));
  });

  test('Cluster 单节点与紧凑模式间距符合定义', () {
    final single = chain(1);
    final layout = ClusterLayout<String>();
    final rt = runtime(single, layout);
    layout.onLayout(view(rt), rt, callback());
    expect(rt[single.root!].x, 50);
    expect(rt[single.root!].y, 0);
    final tree = star(2);
    final compact = ClusterLayout<String>(useCompactGap: true, nodeGap: 20, levelGap: 40, padding: 5);
    final cr = runtime(tree, compact);
    compact.onLayout(view(cr), cr, callback());
    expect(cr[tree.getNode('1')!].x - cr[tree.getNode('0')!].x, 20);
    expect(cr[tree.getNode('0')!].y - cr[tree.root!].y, 40);
  });

  test('TidyTree uniform 单链拉伸后横轴居中', () {
    final tree = chain(3);
    final layout = TidyTreeLayout<String>.uniform(fitMode: TreeFitMode.stretch);
    final rt = runtime(tree, layout);
    layout.onLayout(view(rt), rt, callback());
    for (final n in rt.visibleNodes) {
      expect(rt[n].x, closeTo(50, 1e-9));
    }
  });

  for (final mode in TidyTreeMode.values) {
    test('TidyTree $mode RTL 在非正方形画布上镜像 LTR', () {
      checkMirror((d) => TidyTreeLayout<String>(mode: mode, direction: d));
    });
  }

  test('Cluster 水平方向沿 x 轴递进', () {
    final tree = chain(3);
    final layout = ClusterLayout<String>(direction: Direction.ltr, alignLeaves: false, useCompactGap: true);
    final rt = runtime(tree, layout);
    layout.onLayout(view(rt), rt, callback());
    expect(rt[tree.getNode('2')!].x, greaterThan(rt[tree.root!].x));
    expect(rt[tree.getNode('2')!].y, rt[tree.root!].y);
  });

  test('TidyTree layered 反向末端对齐与正向互为镜像', () {
    checkMirror(
      (d) => TidyTreeLayout<String>.layered(
        direction: d,
        levelAlign: Align.end,
        fitMode: TreeFitMode.contain,
        sizeFun: (n) => Size(n.isLeaf ? 12 : 30, n.isLeaf ? 20 : 50),
      ),
    );
  });

  test('缩进每增加一层仅增加固定步长', () {
    final tree = chain(4);
    final layout = TreeIndentedLayout<String>(indentType: IndentType.align, alignIndentStep: 10);
    final rt = runtime(tree, layout);
    layout.onLayout(view(rt), rt, callback());
    for (var i = 1; i < 4; i++) {
      expect(rt[tree.getNode('$i')!].x - rt[tree.getNode('${i - 1}')!].x, closeTo(10, 1e-9));
    }
  });

  test('思维导图左右分支分别围绕根节点对齐', () {
    final tree = star(4);
    final layout = TreeMindMapLayout<String>(fitMode: TreeFitMode.none);
    final rt = runtime(tree, layout);
    layout.onLayout(view(rt), rt, callback());
    final root = rt[tree.root!];
    for (final left in [true, false]) {
      final ys = tree.root!.children.where((n) => (rt[n].x < root.x) == left).map((n) => rt[n].y).toList()..sort();
      expect((ys.first + ys.last) / 2, closeTo(root.y, 1e-9));
    }
  });

  for (final tidy in [false, true]) {
    test('径向树首尾节点不重合且内部布局不触发回调 useTidy=$tidy', () {
      final tree = star(4);
      final layout = TreeRadialLayout<String>(useTidy: tidy);
      final rt = runtime(tree, layout);
      var calls = 0;
      final cb = LayoutCallback(
        onRepaint: () {},
        onLayoutEnd: () => calls++,
        onRebuildNodesShape: () async {
          calls++;
        },
        onUpdateNodesShapePosition: () {},
      );
      layout.onLayout(view(rt), rt, cb);
      final leaves = tree.root!.children;
      for (var i = 0; i < leaves.length; i++) {
        for (var j = i + 1; j < leaves.length; j++) {
          expect((rt[leaves[i]].center - rt[leaves[j]].center).distance, greaterThan(1));
        }
      }
      expect(calls, 0);
    });
  }

  for (final layout in <RectTreeLayout<String>>[
    TidyTreeLayout.layered(),
    TidyTreeLayout.nonLayered(sizeFun: (_) => const Size(80, 30)),
    TreeIndentedLayout(fitMode: TreeFitMode.contain),
    TreeMindMapLayout(),
    TreeFishboneLayout(),
  ]) {
    test('${layout.runtimeType} 缩小时完整包含节点且重复布局稳定', () {
      final tree = star(10);
      final rt = runtime(tree, layout);
      final v = view(rt, const Size(40, 30));
      layout.onLayout(v, rt, callback());
      final before = [
        for (final n in rt.visibleNodes)
          Rect.fromCenter(center: rt[n].center, width: rt[n].width, height: rt[n].height),
      ];
      for (final r in before) {
        expect(r.left, greaterThanOrEqualTo(-1e-8));
        expect(r.top, greaterThanOrEqualTo(-1e-8));
        expect(r.right, lessThanOrEqualTo(40 + 1e-8));
        expect(r.bottom, lessThanOrEqualTo(30 + 1e-8));
      }
      layout.onLayout(v, rt, callback());
      var i = 0;
      for (final n in rt.visibleNodes) {
        expectRect(Rect.fromCenter(center: rt[n].center, width: rt[n].width, height: rt[n].height), before[i++]);
      }
    });
  }

  test('鱼骨图按不对称子树的左右边界预留列间距', () {
    final tree = Tree<String>()..add(null, 'root');
    for (var i = 0; i < 3; i++) {
      tree.add('root', 'rib$i');
    }
    for (final i in [0, 2]) {
      tree.add('rib$i', 'a$i');
      tree.add('rib$i', 'b$i');
      for (var j = 0; j < 12; j++) {
        tree.add(i == 0 ? 'b$i' : 'a$i', 'leaf$i-$j');
      }
    }
    final layout = TreeFishboneLayout<String>(fitMode: TreeFitMode.none, spineGap: 10);
    final rt = runtime(tree, layout);
    layout.onLayout(view(rt), rt, callback());
    var right = double.negativeInfinity, left = double.infinity;
    tree.getNode('rib0')!.visitBefore((n) {
      right = math.max(right, rt[n].right);
      return VisitResult.continueVisit;
    });
    tree.getNode('rib2')!.visitBefore((n) {
      left = math.min(left, rt[n].left);
      return VisitResult.continueVisit;
    });
    expect(left - right, greaterThanOrEqualTo(10 - 1e-8));
  });

  test('TidyTree nonLayered 水平布局保留节点尺寸方向', () {
    final tree = chain(2);
    final layout = TidyTreeLayout<String>.nonLayered(
      direction: Direction.ltr,
      fitMode: TreeFitMode.none,
      sizeFun: (_) => const Size(80, 20),
    );
    final rt = runtime(tree, layout);
    layout.onLayout(view(rt), rt, callback());
    expect(rt[tree.root!].width, 80);
    expect(rt[tree.root!].height, 20);
  });

  test('TidyTree layered 和 nonLayered 随机树保持节点不相交并可重复运行', () {
    final random = math.Random(7);
    for (var sample = 0; sample < 40; sample++) {
      final tree = Tree<String>();
      final sizes = <String, Size>{};
      for (var i = 0; i < 40; i++) {
        sizes['$i'] = Size(1 + random.nextDouble() * 80, 1 + random.nextDouble() * 100);
        tree.add(i == 0 ? null : '${random.nextInt(i)}', '$i');
      }
      Size size(TreeNode<String> node) => sizes[node.data]!;
      for (final layout in <RectTreeLayout<String>>[
        TidyTreeLayout.nonLayered(sizeFun: size, levelGap: 5, nodeGap: 3),
        TidyTreeLayout.layered(sizeFun: size, levelGap: 5, nodeGap: 3),
      ]) {
        final rt = runtime(tree, layout);
        List<Rect> run() {
          layout.onLayout(view(rt), rt, callback());
          return [
            for (final node in rt.visibleNodes)
              Rect.fromCenter(center: rt[node].center, width: rt[node].width, height: rt[node].height),
          ];
        }

        final nodes = run();
        for (var i = 0; i < nodes.length; i++) {
          for (var j = i + 1; j < nodes.length; j++) {
            expect(nodes[i].overlaps(nodes[j]), isFalse, reason: '$layout $sample $i $j');
          }
        }
        expect(run(), nodes);
      }
    }
  });

  test('Pack 随机树保持父包含、兄弟不重叠与确定性', () {
    final random = math.Random(11);
    for (var sample = 0; sample < 30; sample++) {
      final tree = Tree<String>()..add(null, '0');
      final values = <String, double>{};
      for (var i = 1; i < 30; i++) {
        tree.add('${random.nextInt(i)}', '$i');
        values['$i'] = random.nextDouble() * 100;
      }
      final layout = PackLayout<String>((n) => values[n] ?? 0, paddingFun: (_) => 0);
      final rt = runtime(tree, layout);
      layout.onLayout(view(rt), rt, callback());
      final before = <String, (double, double, double)>{};
      for (final n in rt.visibleNodes) {
        final a = rt[n];
        before[n.data] = (a.x, a.y, a.r);
        if (n.parent != null) {
          final p = rt[n.parent!];
          expect((Offset(a.x, a.y) - Offset(p.x, p.y)).distance + a.r, lessThanOrEqualTo(p.r + 1e-6));
        }
        for (var i = 0; i < n.children.length; i++) {
          for (var j = i + 1; j < n.children.length; j++) {
            final a = rt[n.children[i]], b = rt[n.children[j]];
            expect((Offset(a.x, a.y) - Offset(b.x, b.y)).distance, greaterThanOrEqualTo(a.r + b.r - 1e-5));
          }
        }
      }
      layout.onLayout(view(rt), rt, callback());
      for (final n in rt.visibleNodes) {
        expect((rt[n].x, rt[n].y, rt[n].r), before[n.data]);
      }
    }
  });

  test('全零 Pack 后代仍与父节点位于同一中心', () {
    final tree = star(5);
    final layout = PackLayout<String>((_) => 0);
    final rt = runtime(tree, layout);
    layout.onLayout(view(rt), rt, callback());
    for (final n in rt.visibleNodes) {
      expect(rt[n].x, 50);
      expect(rt[n].y, 50);
      expect(rt[n].r, 0);
    }
  });
}

Tree<String> star(int count) {
  final tree = Tree<String>()..add(null, 'root');
  for (var i = 0; i < count; i++) {
    tree.add('root', '$i');
  }
  return tree;
}

Tree<String> chain(int count) {
  final tree = Tree<String>();
  for (var i = 0; i < count; i++) {
    tree.add(i == 0 ? null : '${i - 1}', '$i');
  }
  return tree;
}

Rect rect(RectLayoutAttr a) => Rect.fromLTRB(a.left, a.top, a.right, a.bottom);
void expectRect(Rect actual, Rect expected) {
  expect(actual.left, closeTo(expected.left, 1e-7));
  expect(actual.top, closeTo(expected.top, 1e-7));
  expect(actual.right, closeTo(expected.right, 1e-7));
  expect(actual.bottom, closeTo(expected.bottom, 1e-7));
}

void checkMirror(RectTreeLayout<String> Function(Direction) make) {
  final tree = chain(3);
  final l = make(Direction.ltr), r = make(Direction.rtl);
  final a = runtime(tree, l), b = runtime(tree, r);
  l.onLayout(view(a, const Size(400, 200)), a, callback());
  r.onLayout(view(b, const Size(400, 200)), b, callback());
  for (final n in a.visibleNodes) {
    expect(a[n].x + b[n].x, closeTo(400, 1e-8));
    expect(a[n].y, closeTo(b[n].y, 1e-8));
  }
}

TreeLayoutRuntime<String, A, E> runtime<A extends LayoutAttr, E extends LayoutAttr>(
  Tree<String> tree,
  HierarchicalLayout<String, A, E> layout,
) {
  final context = _TestContext();
  final mark = TreeMark<String>(
    layout: layout,
    dataProvider: ConstTreeDataProvider(tree, idGetter: (n) => n.data),
  );
  final vertices = <TreeNode<String>, LeafElement>{};
  var index = 0;
  tree.visitBefore((node) {
    vertices[node] = LeafElement(
      context,
      datum: Datum(
        node.data,
        mark: mark,
        markIndex: 0,
        rowData: DataRow.of(rawData: node, index: index),
        index: index,
      ),
    );
    index++;
    return VisitResult.continueVisit;
  });
  return TreeLayoutRuntime(
    context: context,
    mark: mark,
    data: tree,
    vertexNodeMap: vertices,
    vertexBuilder: layout.generateNodeAttr,
    edgeBuilder: layout.generateEdgeAttr,
    nodeIdGetter: (n) => n.data,
  );
}

CoreMarkView view(TreeLayoutRuntime rt, [Size size = const Size(100, 100)]) => _FakeView(size, rt.context);
LayoutCallback callback() => LayoutCallback(
  onRepaint: () {},
  onLayoutEnd: () {},
  onRebuildNodesShape: () async {},
  onUpdateNodesShapePosition: () {},
);

class _FakeView implements CoreMarkView {
  @override
  final Size size;
  @override
  final Context context;
  _FakeView(this.size, this.context);
  @override
  double get width => size.width;
  @override
  double get height => size.height;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestContext implements Context {
  @override
  double get devicePixelRatio => 1;
  @override
  ChartOption get option => ChartOption(marks: const []);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
