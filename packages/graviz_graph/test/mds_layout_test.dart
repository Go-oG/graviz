import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

void main() {
  final callback = LayoutCallback(
    onRepaint: () {},
    onLayoutEnd: () {},
    onRebuildNodesShape: () {},
    onUpdateNodesShapePosition: null,
  );

  test('MDS 忽略边方向、权重和自环，默认每跳 50 并保持指定中心', () async {
    final vertices = [
      for (final id in ['a', 'b', 'c']) Vertex<int>(id: id),
    ];
    final graph = Graph<int, int>(vertices: vertices, directed: true, allowSelfLoop: true)
      ..addEdge(id: 'ab', fromVid: 'a', toVid: 'b', weight: 3)
      ..addEdge(id: 'cb', fromVid: 'c', toVid: 'b', weight: 20)
      ..addEdge(id: 'bb', fromVid: 'b', toVid: 'b');
    final runtime = _Runtime(graph, vertices);
    final layout = GraphMDSLayout<int, int>(center: const [Num.percent(0.3), Num.percent(0.7)]);
    await layout.onLayout(_View(), runtime, callback);

    expect(runtime[vertices[1]].center, offsetMoreOrLessEquals(const Offset(30, 70)));
    expect(runtime.distance(0, 1), closeTo(50, 1e-6));
    expect(runtime.distance(1, 2), closeTo(50, 1e-6));
    expect(runtime.distance(0, 2), closeTo(100, 1e-6));
  });

  test('不可达距离使用最大有限距离，全孤立图也能确定性布局', () async {
    final vertices = [
      for (final id in ['a', 'b', 'c']) Vertex<int>(id: id),
    ];
    final graph = Graph<int, int>(vertices: vertices);
    final layout = GraphMDSLayout<int, int>(linkDistance: 20);
    for (final connected in [false, true]) {
      if (connected) graph.addEdge(id: 'ab', fromVid: 'a', toVid: 'b');
      final runtime = _Runtime(graph, vertices);
      await layout.onLayout(_View(), runtime, callback);
      expect(runtime.distance(0, 1), closeTo(20, 1e-6));
      expect(runtime.distance(1, 2), closeTo(20, 1e-6));
      expect(runtime.distance(0, 2), closeTo(20, 1e-6));
      final before = [for (final v in vertices) runtime[v].center];
      await layout.onLayout(_View(), runtime, callback);
      expect([for (final v in vertices) runtime[v].center], before);
    }
  });

  test('过滤节点不参与最短路，单个可见节点居中', () async {
    final vertices = [
      for (final id in ['a', 'b', 'c']) Vertex<int>(id: id),
    ];
    final graph = Graph<int, int>(vertices: vertices)
      ..addEdge(id: 'ab', fromVid: 'a', toVid: 'b')
      ..addEdge(id: 'bc', fromVid: 'b', toVid: 'c');
    final runtime = _Runtime(graph, vertices);
    final layout = GraphMDSLayout<int, int>();
    runtime.vertexNodeMap.remove(vertices[1]);
    await layout.onLayout(_View(), runtime, callback);
    expect(runtime.attrs.containsKey(vertices[1]), false);
    expect(runtime.distance(0, 2), closeTo(50, 1e-6));
    runtime.vertexNodeMap.remove(vertices[2]);
    await layout.onLayout(_View(), runtime, callback);
    expect(runtime[vertices[0]].center, const Offset(50, 50));
  });

  test('自定义距离与 runMDS 一致，重奇异值保留两个正交方向', () async {
    final vertices = List.generate(4, (i) => Vertex<int>(id: '$i', data: i));
    final graph = Graph<int, int>(vertices: vertices);
    final runtime = _Runtime(graph, vertices);
    const square = [Offset.zero, Offset(1, 0), Offset(1, 1), Offset(0, 1)];
    final matrix = [
      for (final p in square) [for (final q in square) (p - q).distance],
    ];
    final layout = GraphMDSLayout<int, int>(linkDistance: 17, distanceFun: (a, b) => matrix[a.data!][b.data!]);
    final projection = layout.runMDS(matrix, 2, 17);
    await layout.onLayout(_View(), runtime, callback);
    for (var i = 0; i < 4; i++) {
      for (var j = 0; j < 4; j++) {
        final expected = (square[i] - square[j]).distance * 17;
        expect(runtime.distance(i, j), closeTo(expected, 1e-6));
        expect((projection[i] - projection[j]).distance, closeTo(expected, 1e-6));
      }
    }
    expect(matrix[0][2], sqrt2);
    expect(layout.runMDS(matrix, 1).every((p) => p.dy == 0), true);
  });

  test('非欧氏图距离按奇异值排序，保留绝对值最大的负特征值对应方向', () {
    // 完全二部图 K4,4 双中心化后的非零特征值为 -4 和六个 2。
    final matrix = List.generate(
      8,
      (i) => List.generate(
        8,
        (j) => i == j
            ? 0.0
            : i ~/ 4 == j ~/ 4
            ? 2.0
            : 1.0,
      ),
    );
    final points = GraphMDSLayout<int, int>().runMDS(matrix);
    expect(points.fold<double>(0, (s, p) => s + p.dx * p.dx), closeTo(4, 1e-6));
    expect(points.fold<double>(0, (s, p) => s + p.dy * p.dy), closeTo(2, 1e-6));
    expect(points.fold<double>(0, (s, p) => s + p.dx * p.dy), closeTo(0, 1e-6));
  });

  test('狭长矩形保留较短的主轴，缩放前后距离一致', () {
    const points = [Offset.zero, Offset(10000, 0), Offset(10000, 1), Offset(0, 1)];
    final matrix = [
      for (final p in points) [for (final q in points) (p - q).distance],
    ];
    final result = GraphMDSLayout<int, int>().runMDS(matrix, 2, 2);
    expect((result[0] - result[1]).distance, closeTo(20000, 1e-5));
    expect((result[1] - result[2]).distance, closeTo(2, 1e-5));
  });

  test('防重叠按节点大小和留白分散同坐标节点，并保持质心', () async {
    final vertices = List.generate(6, (i) => Vertex<int>(id: '$i'));
    final graph = Graph<int, int>(vertices: vertices);
    final runtime = _Runtime(graph, vertices);
    for (final v in vertices) {
      runtime[v].width = v == vertices.first ? 20 : 12;
    }
    for (final avoid in [true, false]) {
      final layout = GraphMDSLayout<int, int>(distanceFun: (_, _) => 0, nodeSpaceFun: (_) => 2, preventOverlap: avoid);
      await layout.onLayout(_View(), runtime, callback);
      var sum = Offset.zero;
      for (var i = 0; i < vertices.length; i++) {
        sum += runtime[vertices[i]].center;
        for (var j = i + 1; j < vertices.length; j++) {
          if (avoid) {
            expect(runtime.distance(i, j), greaterThanOrEqualTo((i == 0 ? 20 : 16) - 1e-3));
          } else {
            expect(runtime.distance(i, j), 0);
          }
        }
      }
      expect(sum / vertices.length.toDouble(), offsetMoreOrLessEquals(const Offset(50, 50)));
    }
  });

  test('MDS 的无权路径距离在异步计算后保持比例', () async {
    final vertices = [Vertex<int>(id: 'a'), Vertex<int>(id: 'b'), Vertex<int>(id: 'c')];
    final graph = Graph<int, int>(vertices: vertices, directed: false);
    graph.addEdge(id: 'ab', fromVid: 'a', toVid: 'b');
    graph.addEdge(id: 'bc', fromVid: 'b', toVid: 'c');
    final runtime = _Runtime(graph, vertices);
    await GraphMDSLayout<int, int>(linkDistance: 10).onLayout(_View(), runtime, callback);
    expect(runtime.distance(0, 1), closeTo(10, 0.1));
    expect(runtime.distance(1, 2), closeTo(10, 0.1));
    expect(runtime.distance(0, 2), closeTo(20, 0.1));
  });

  test('节点超过 MDS 上限时使用确定性环形回退', () async {
    final vertices = List.generate(2001, (i) => Vertex<int>(id: 'v$i'));
    final graph = Graph<int, int>(vertices: vertices, directed: false);
    final runtime = _Runtime(graph, vertices);

    await GraphMDSLayout<int, int>(linkDistance: 10).onLayout(_View(), runtime, callback);

    final first = runtime[vertices.first];
    final second = runtime[vertices[1]];
    final last = runtime[vertices.last];
    expect(first.x.isFinite && first.y.isFinite, true);
    expect(last.x.isFinite && last.y.isFinite, true);
    expect(first.x == second.x && first.y == second.y, isFalse);
    final centerDistance = sqrt(pow(first.x - 50, 2) + pow(first.y - 50, 2));
    expect(centerDistance, closeTo(40, 0.5));
  });
  test('旧视图销毁后仍完成最新视图的排队布局', () async {
    final vertices = [Vertex<int>(id: 'a'), Vertex<int>(id: 'b')];
    final graph = Graph<int, int>(vertices: vertices, directed: false);
    graph.addEdge(id: 'ab', fromVid: 'a', toVid: 'b');
    final layout = GraphMDSLayout<int, int>();
    final oldView = _View();
    final oldRuntime = _Runtime(graph, vertices);
    final skippedRuntime = _Runtime(graph, vertices);
    final latestRuntime = _Runtime(graph, vertices);
    final first = layout.onLayout(oldView, oldRuntime, callback);
    layout.stopLayout();
    oldView.disposed = true;
    final skipped = layout.onLayout(_View(), skippedRuntime, callback);
    layout.stopLayout();
    var completed = false;
    final latest = layout.onLayout(_View(), latestRuntime, callback).then((_) => completed = true);
    await Future<void>.value();
    expect(completed, false);
    await Future.wait([first, skipped, latest]);
    expect(oldRuntime.attrs, isEmpty);
    expect(skippedRuntime.attrs, isEmpty);
    expect(latestRuntime.attrs, hasLength(2));
    expect(latestRuntime[vertices.first].x.isFinite, true);
  });
}

class _View extends Fake implements CoreMarkView {
  bool disposed = false;
  @override
  bool get isDisposed => disposed;
  @override
  double get width => 100;
  @override
  double get height => 100;
}

class _Runtime extends Fake implements GraphLayoutRuntime<int, int, Rect2LayoutAttr, LineLayoutAttr> {
  _Runtime(this.data, this.vertexList);
  @override
  final Graph<int, int> data;
  @override
  final List<Vertex<int>> vertexList;
  @override
  late final Map<Vertex<int>, LeafElement> vertexNodeMap = {for (final v in vertexList) v: _Element()};
  final attrs = <Vertex<int>, Rect2LayoutAttr>{};

  double distance(int i, int j) => (this[vertexList[i]].center - this[vertexList[j]].center).distance;

  @override
  Rect2LayoutAttr operator [](Vertex<int> vertex) =>
      attrs.putIfAbsent(vertex, () => Rect2LayoutAttr(width: 1, height: 1));
}

class _Element extends Fake implements LeafElement {}
