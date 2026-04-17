import 'dart:ui';

import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

void main() {
  for (final (name, createLayout) in <(String, GraphLayout<int, int, LayoutAttr, LayoutAttr> Function())>[
    ('网格', () => GraphGridLayout<int, int>()),
    ('环形', () => GCircularLayout<int, int>()),
  ]) {
    for (final hasEdges in [false, true]) {
      testWidgets('$name 布局未提供连线几何时不自动补线，原始边数据：$hasEdges', (tester) async {
        await _withGraph(
          tester,
          createLayout(),
          hasEdges: hasEdges,
          check: (view) async {
            final runtime = view.renderData!;
            expect(runtime.data.edgeCount, hasEdges ? 1 : 0);
            Future<void> expectNoLines() async {
              for (final edge in runtime.edgeElementList) {
                final shape = edge.shape;
                if (shape is LineShape) {
                  expect(shape.start, shape.end);
                } else {
                  expect(shape, isA<EmptyShape>());
                }
              }
              final recorder = PictureRecorder();
              final canvas = Canvas2.from(() {}, Canvas(recorder));
              view.onDrawEdges(canvas, RectBoundary.fromLTWH(0, 0, 400, 300));
              final picture = recorder.endRecording();
              await tester.runAsync(() async {
                final image = await picture.toImage(400, 300);
                final pixels = await image.toByteData(format: ImageByteFormat.rawRgba);
                expect(pixels!.buffer.asUint8List().every((value) => value == 0), true);
                image.dispose();
              });
              picture.dispose();
            }

            await expectNoLines();
            final node = runtime.data.vertexOf('a');
            view.graphLayout.dragNode(view, runtime, node, const Offset(100, 100));
            final update = view.refreshNodePositions(node: node);
            await tester.pump();
            await update;
            await expectNoLines();
          },
        );
      });
    }
  }

  testWidgets('随机布局绘制实际边，端点随节点位置更新', (tester) async {
    await _withGraph(
      tester,
      GRandomLayout<int, int>(),
      hasEdges: true,
      check: (view) async {
        final runtime = view.renderData!;
        final source = runtime.data.vertexOf('a');
        final target = runtime.data.vertexOf('b');
        final edge = runtime.edgeElementList.single;
        final shape = edge.shape as LineShape;
        expect(shape.start, offsetMoreOrLessEquals(runtime.element(source)!.boundary.boxCenter));
        expect(shape.end, offsetMoreOrLessEquals(runtime.element(target)!.boundary.boxCenter));
        expect(shape.start, isNot(shape.end));

        final moved = shape.start + const Offset(1, 1);
        view.graphLayout.dragNode(view, runtime, source, moved);
        final update = view.refreshNodePositions(node: source);
        await tester.pump();
        await update;

        expect(edge.shape, same(shape));
        expect(shape.start, moved);
        expect(shape.end, offsetMoreOrLessEquals(runtime.element(target)!.boundary.boxCenter));
      },
    );
  });

  testWidgets('随机布局保留可见节点并隐藏端点被过滤的边', (tester) async {
    await _withGraph(
      tester,
      GRandomLayout<int, int>(),
      hasEdges: true,
      transforms: [FilterMarkTransform((row) => (row.firstRawDataOf as Vertex<int>).id != 'b')],
      check: (view) async {
        final runtime = view.renderData!;
        expect(runtime.vertexNodeMap.keys.map((node) => node.id), unorderedEquals(['a', 'c']));
        expect(runtime.edgeElementList.single.shape, isA<EmptyShape>());
      },
    );
  });

  testWidgets('自定义连线几何在创建及位置刷新时保持布局定义', (tester) async {
    await _withGraph(
      tester,
      _RoutedLayout(),
      hasEdges: true,
      check: (view) async {
        void expectRoute() {
          final shape = view.renderData!.edgeElementList.single.shape as LineShape;
          expect(shape.start, const Offset(30, 40));
          expect(shape.end, const Offset(60, 70));
        }

        expectRoute();
        final update = view.refreshNodePositions();
        await tester.pump();
        await update;
        expectRoute();
      },
    );
  });
}

Future<void> _withGraph(
  WidgetTester tester,
  GraphLayout<int, int, LayoutAttr, LayoutAttr> layout, {
  required bool hasEdges,
  required Future<void> Function(GraphView<int, int>) check,
  List<MarkTransform> transforms = const [],
}) async {
  final graph = Graph<int, int>(
    vertices: [
      Vertex(id: 'a'),
      Vertex(id: 'b'),
      Vertex(id: 'c'),
    ],
  );
  if (hasEdges) graph.addEdge(id: 'ab', fromVid: 'a', toVid: 'b');
  final provider = ConstGraphDataProvider(graph);
  final mark = GraphMark<int, int>(
    layout: layout,
    dataProvider: provider,
    transforms: transforms,
    encoders: [
      Encoder.valueOf(
        dim: Dim.style,
        value: const PaintStyle.fill(fillColor: Color(0xFFFF0000)),
      ),
    ],
  );
  final option = ChartOption.custom(marks: [mark], animation: AnimationSpec.none, interactions: const []);
  await tester.pumpWidget(
    fw.Directionality(
      textDirection: fw.TextDirection.ltr,
      child: fw.Center(child: fw.SizedBox(width: 400, height: 300, child: Chart(option))),
    ),
  );
  await tester.pumpAndSettle();
  await check(option.context!.viewManager.markViewMap[mark]! as GraphView<int, int>);
  await tester.pumpWidget(const fw.SizedBox.shrink());
  provider.dispose();
  layout.dispose();
  expect(tester.takeException(), isNull);
}

class _RoutedLayout extends GCircularLayout<int, int> {
  @override
  LineLayoutAttr buildEdgeAttr(Edge<int> edge) => _RouteAttr();
}

class _RouteAttr extends LineLayoutAttr {
  @override
  Shape toShape(MarkView view, MarkElement element, ShapeSpec shapeType, LineStyle lineStyle, List<double> dash) =>
      LineShape(const Offset(30, 40), const Offset(60, 70));
}
