import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

void main() {
  test('MDS 的无权路径距离在异步计算后保持比例', () async {
    final vertices = [Vertex<int>(id: 'a'), Vertex<int>(id: 'b'), Vertex<int>(id: 'c')];
    final graph = Graph<int, int>(vertices: vertices, directed: false);
    graph.addEdge(id: 'ab', fromVid: 'a', toVid: 'b');
    graph.addEdge(id: 'bc', fromVid: 'b', toVid: 'c');
    final runtime = _Runtime(graph, vertices);
    await GraphMDSLayout<int, int>(linkDistance: 10).onLayout(
      _View(),
      runtime,
      LayoutCallback(
        onRepaint: () {},
        onLayoutEnd: () {},
        onRebuildNodesShape: () {},
        onUpdateNodesShapePosition: null,
      ),
    );
    double distance(int a, int b) {
      final p = runtime[vertices[a]];
      final q = runtime[vertices[b]];
      return sqrt(pow(p.x - q.x, 2) + pow(p.y - q.y, 2));
    }

    expect(distance(0, 1), closeTo(10, 0.1));
    expect(distance(1, 2), closeTo(10, 0.1));
    expect(distance(0, 2), closeTo(20, 0.1));
  });

  test('节点超过 MDS 上限时使用确定性环形回退', () async {
    final vertices = List.generate(2001, (i) => Vertex<int>(id: 'v$i'));
    final graph = Graph<int, int>(vertices: vertices, directed: false);
    final runtime = _Runtime(graph, vertices);

    await GraphMDSLayout<int, int>(linkDistance: 10).onLayout(
      _View(),
      runtime,
      LayoutCallback(
        onRepaint: () {},
        onLayoutEnd: () {},
        onRebuildNodesShape: () {},
        onUpdateNodesShapePosition: null,
      ),
    );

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
    final callback = LayoutCallback(
      onRepaint: () {},
      onLayoutEnd: () {},
      onRebuildNodesShape: () {},
      onUpdateNodesShapePosition: null,
    );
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
  final attrs = <Vertex<int>, Rect2LayoutAttr>{};
  @override
  Rect2LayoutAttr operator [](Vertex<int> vertex) =>
      attrs.putIfAbsent(vertex, () => Rect2LayoutAttr(width: 1, height: 1));
}
