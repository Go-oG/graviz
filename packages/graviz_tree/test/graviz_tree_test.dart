import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

void main() {
  test('ResquareLayout refreshes row cache when same-count children change', () {
    final tree = Tree<String>();
    tree.add(null, 'root');
    tree.add('root', 'a');
    tree.add('root', 'b');

    final values = <String, double>{'a': 1, 'b': 1, 'c': 1};
    final layout = RectTreeMapLayout<String>(
      layout: const ResquareLayout(),
      valueFun: (node) => values[node.data] ?? 0,
      round: false,
    );

    var runtime = _buildRuntime(tree, layout);
    layout.onLayout(_FakeTransformMarkView(const Size(100, 100), runtime.context), runtime, _noopLayoutCallback());

    tree.remove('a');
    final newNode = tree.add('root', 'c');

    runtime = _buildRuntime(tree, layout);
    layout.onLayout(_FakeTransformMarkView(const Size(100, 100), runtime.context), runtime, _noopLayoutCallback());

    final attr = runtime[newNode];
    expect(attr.right, greaterThan(attr.left));
    expect(attr.bottom, greaterThan(attr.top));
  });
}

TreeMapRuntime<String> _buildRuntime(Tree<String> tree, RectTreeMapLayout<String> layout) {
  final mark = TreeMapMark<String>(
    transformLayout: layout,
    dataProvider: ConstTreeDataProvider(tree, idGetter: (node) => node.data),
  );
  final context = _TestContext();
  final vertexMap = <TreeNode<String>, LeafElement>{};
  var index = 0;
  tree.visitBefore((node) {
    vertexMap[node] = LeafElement(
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

  return TreeLayoutRuntime<String, RectLayoutAttr, NoneLayoutAttr>(
    context: context,
    mark: mark,
    data: tree,
    vertexNodeMap: vertexMap,
    vertexBuilder: layout.generateNodeAttr,
    edgeBuilder: layout.generateEdgeAttr,
    nodeIdGetter: (node) => node.data,
  );
}

LayoutCallback _noopLayoutCallback() {
  return LayoutCallback(
    onRepaint: () {},
    onLayoutEnd: () {},
    onRebuildNodesShape: () async {},
    onUpdateNodesShapePosition: () {},
  );
}

class _FakeTransformMarkView implements CoreMarkView {
  @override
  final Size size;

  @override
  final Context context;

  _FakeTransformMarkView(this.size, this.context);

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
