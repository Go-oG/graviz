import 'dart:ui';

import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

void main() {
  for (final outer in [false, true]) {
    testWidgets('组合布局在${outer ? '外层' : '组内'}迭代结束前逐帧更新节点、组框和连线', (tester) async {
      final graph = Graph<int, int>(
        vertices: [
          for (final id in ['g', 'a', 'b', 'c']) Vertex(id: id),
        ],
      )..addEdge(id: 'ac', fromVid: 'a', toVid: 'c');
      final motion = FruchtermanLayout<int, int>(
        initialPosFun: (v) => Offset(v.id == 'a' || v.id == 'g' ? 0 : 60, 0),
        gravity: 0,
        speed: 80,
        maxIterations: 8,
        maxFrameBudget: Duration.zero,
        fpsRatio: 0,
      );
      final grid = GraphGridLayout<int, int>(cols: 2, fullCanvas: false);
      final layout = ComboCombinedLayout<int, int>(
        isCombo: (v) => v.id == 'g',
        groupId: (v) => v.id == 'c' ? null : 'g',
        layout: (_) => outer ? grid : motion,
        outerLayout: outer ? motion : grid,
        nodeSizeFun: (_) => const Size.square(10),
      );
      final provider = ConstGraphDataProvider(graph);
      final mark = GraphMark<int, int>(
        layout: layout,
        dataProvider: provider,
        encoders: [
          shapeOf((v) => v.id == 'g' ? ShapeSpec.rect : ShapeSpec.circle),
        ],
      );
      final option = ChartOption.custom(
        marks: [mark],
        animation: AnimationSpec.none,
        interactions: const [],
      );
      await tester.pumpWidget(
        fw.Directionality(
          textDirection: fw.TextDirection.ltr,
          child: fw.Center(
            child: fw.SizedBox(width: 400, height: 300, child: Chart(option)),
          ),
        ),
      );
      await tester.pump();
      final view =
          option.context!.viewManager.markViewMap[mark]! as GraphView<int, int>;
      final runtime = view.renderData!;
      Rect bounds(String id) =>
          runtime.element(graph.vertexOf(id))!.boundary.asRect;
      double distance() =>
          bounds(outer ? 'c' : 'b').center.dx -
          bounds(outer ? 'g' : 'a').center.dx;
      for (var i = 0; i < 3; i++) {
        expect(motion.isLayoutRunning, true);
        expect(view.getAllElements(), hasLength(5));
        expect(
          bounds('g').width,
          closeTo(bounds('b').right - bounds('a').left + 20, 1e-6),
        );
        final line = runtime.edgeElementList.single.shape as LineShape;
        expect(line.start, offsetMoreOrLessEquals(bounds('a').center));
        expect(line.end, offsetMoreOrLessEquals(bounds('c').center));
        final before = distance();
        await tester.pump(const Duration(milliseconds: 17));
        expect(distance(), greaterThan(before));
      }
      await tester.pumpAndSettle();
      expect(motion.isLayoutRunning, isFalse);
      expect(view.getAllElements(), hasLength(5));
      await tester.pumpWidget(const fw.SizedBox.shrink());
      layout.dispose();
      provider.dispose();
    });
  }
}
