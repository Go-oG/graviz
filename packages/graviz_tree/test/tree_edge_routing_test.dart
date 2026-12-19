import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import 'layout_algorithm_test.dart' show runtime, star;
import 'support/tree_scene.dart';

Rect _box(TreeScene scene, String id) => scene.element(id).boundary.asRect;

TreeEdgeShape _edge(TreeScene scene, String from, String to) {
  final edge = scene.view.renderData!.edgeMap[scene.node(from)]![scene.node(to)]!;
  final shape = edge.shape as TreeEdgeShape;
  var previous = shape.curves.first.start;
  for (final c in shape.curves) {
    expect(c.start, previous);
    expect(c.c1.isFinite && c.c2.isFinite && c.end.isFinite, true);
    previous = c.end;
  }
  return shape;
}

void main() {
  test('Overlapping sibling links keep insertion order across individual and batched creation', () {
    for (final batched in [false, true]) {
      final tree = star(32);
      final root = tree.root!;
      final data = runtime(tree, ClusterLayout<String>());
      final order = root.children.reversed.toList();
      for (final child in order) {
        if (batched) {
          data.edgeOfWithParent(root, child, data.ensureEdgeMapFor(root), root.data);
        } else {
          data.edgeOf(root, child);
        }
      }
      data.edgeOf(root, order.first);
      expect(data.unmodifiedEdges.map((edge) => edge.to), orderedEquals(order));
    }
  });

  testWidgets('Indented links leave the bottom and turn to either side, with optional fillets', (tester) async {
    for (final (direction, radius) in [(Direction.ltr, 0.0), (Direction.rtl, 4.0), (Direction.h, 1000.0)]) {
      final scene = await showTree(
        tester,
        tree: star(2),
        shape: ShapeSpec.rect,
        layout: TreeIndentedLayout<String>(direction: direction, nodeSize: const Size(30, 12), cornerRadius: radius),
      );
      final start = _box(scene, 'root').bottomCenter;
      for (final id in ['0', '1']) {
        final child = _box(scene, id);
        final end = child.center.dx > start.dx ? child.centerLeft : child.centerRight;
        final shape = _edge(scene, 'root', id);
        final curves = shape.curves;
        expect(curves.first.start, start);
        expect(curves.last.end, end);
        expect(curves.first.end.dx, start.dx);
        expect(curves.last.start.dy, end.dy);
        expect(curves.length, radius == 0 ? 2 : 3);
        final r = math.min(radius, math.min(end.dy - start.dy, (end.dx - start.dx).abs()) / 2);
        expect(curves.first.end.dy, closeTo(end.dy - r, 1e-6));
        expect((curves.last.start.dx - start.dx).abs(), closeTo(r, 1e-6));
        if (r > 0) {
          expect(curves[1].c1.dx, start.dx);
          expect(curves[1].c2.dy, end.dy);
          expect(shape.contains(curves[1].pointAt(0.5)), true);
        }
      }
      await scene.close(tester);
    }
  });

  testWidgets('Fixed indentation keeps the trunk in the gutter of wide cards', (tester) async {
    for (final direction in [Direction.ltr, Direction.rtl]) {
      final scene = await showTree(
        tester,
        tree: star(2),
        shape: ShapeSpec.rect,
        layout: TreeIndentedLayout<String>(
          direction: direction,
          indentType: IndentType.align,
          alignIndentStep: 12,
          nodeSize: const Size(96, 18),
        ),
      );
      final first = _box(scene, '0');
      final second = _box(scene, '1');
      final trunk = _edge(scene, 'root', '1').curves;
      final right = direction == Direction.ltr;
      expect(trunk.first.start.dx, right ? first.left - 6 : first.right + 6);
      expect(trunk.first.end.dx, trunk.first.start.dx);
      expect(trunk.last.end, right ? second.centerLeft : second.centerRight);
      await scene.close(tester);
    }
  });

  testWidgets('Zero indent collapses the bend and clips to the actual circle diameter', (tester) async {
    final scene = await showTree(
      tester,
      tree: star(1),
      layout: TreeIndentedLayout<String>(indentType: IndentType.align, alignIndentStep: 0, nodeSize: const Size(8, 24)),
    );
    final segment = _edge(scene, 'root', '0').curves.single;
    expect(segment.start, _box(scene, 'root').bottomCenter);
    expect(segment.end, _box(scene, '0').topCenter);
    await scene.close(tester);
  });

  testWidgets('Cluster and uniform tidy follow the depth axis even when siblings are far apart', (tester) async {
    for (final direction in Direction.values) {
      for (final layout in <RectTreeLayout<String>>[
        ClusterLayout(direction: direction, useCompactGap: true, nodeGap: 140, levelGap: 30),
        TidyTreeLayout.uniform(direction: direction, fitMode: TreeFitMode.none, nodeGap: 140, levelGap: 30),
      ]) {
        final scene = await showTree(tester, tree: star(2), layout: layout);
        final shape = _edge(scene, 'root', '0');
        final c = shape.curves.single;
        expect(c.start, _box(scene, 'root').center);
        expect(c.end, _box(scene, '0').center);
        final d = (c.end - c.start) * 0.5;
        final handle = layout.horizontalLinks! ? Offset(d.dx, 0) : Offset(0, d.dy);
        expect(handle.distance, 15);
        expect(c.c1, c.start + handle);
        expect(c.c2, c.end - handle);
        expect(shape.contains(c.pointAt(0.25)), true);
        expect(shape.contains(c.start + d * 0.5), false);
        await scene.close(tester);
      }
    }
  });

  testWidgets('Layered elbows share the free gap ahead of uneven siblings after fitting', (tester) async {
    for (final direction in [Direction.ttb, Direction.rtl]) {
      final vertical = direction == Direction.ttb;
      final scene = await showTree(
        tester,
        tree: star(3),
        shape: ShapeSpec.rect,
        layout: TidyTreeLayout<String>.layered(
          direction: direction,
          levelAlign: Align.end,
          levelGap: 12,
          fitMode: TreeFitMode.stretch,
          sizeFun: (n) => Size.square(n.data == '1' ? 80 : 16),
        ),
      );
      final root = _box(scene, 'root');
      final nearest = _box(scene, '1');
      final mid = vertical ? (root.bottom + nearest.top) / 2 : (root.left + nearest.right) / 2;
      for (final id in ['0', '2']) {
        final child = _box(scene, id);
        final curves = _edge(scene, 'root', id).curves;
        expect(curves.first.start, vertical ? root.bottomCenter : root.centerLeft);
        expect(curves.last.end, vertical ? child.topCenter : child.centerRight);
        expect(curves, hasLength(5));
        expect(vertical ? curves[2].start.dy : curves[2].start.dx, closeTo(mid, 1e-6));
        expect(vertical ? curves[2].end.dy : curves[2].end.dx, closeTo(mid, 1e-6));
      }
      await scene.close(tester);
    }
  });

  testWidgets('Non-layered tidy and mind maps attach cubic tangents to facing node sides', (tester) async {
    for (final layout in <RectTreeLayout<String>>[
      TidyTreeLayout.nonLayered(direction: Direction.rtl, fitMode: TreeFitMode.none, nodeSize: const Size(30, 18)),
      TreeMindMapLayout(fitMode: TreeFitMode.none, nodeSize: const Size(30, 18)),
    ]) {
      final scene = await showTree(tester, tree: star(4), layout: layout, shape: ShapeSpec.rect);
      final root = _box(scene, 'root');
      for (final id in ['0', '1', '2', '3']) {
        final child = _box(scene, id);
        final right = child.center.dx > root.center.dx;
        final c = _edge(scene, 'root', id).curves.single;
        expect(c.start, right ? root.centerRight : root.centerLeft);
        expect(c.end, right ? child.centerLeft : child.centerRight);
        expect(c.c1.dy, c.start.dy);
        expect(c.c2.dy, c.end.dy);
        expect((c.c1.dx - c.start.dx).sign, right ? 1 : -1);
        expect((c.end.dx - c.c2.dx).sign, right ? 1 : -1);
      }
      await scene.close(tester);
    }
  });

  testWidgets('Radial handles track a shifted origin, rotation and either sweep direction', (tester) async {
    for (final tidy in [true, false]) {
      final scene = await showTree(
        tester,
        layout: TreeRadialLayout<String>(
          useTidy: tidy,
          center: const [Num.fixed(115), Num.fixed(137)],
          rotateAngle: const Angle.radians(1.1),
          sweepAngle: const Angle.radians(4.2),
          clockwise: tidy,
        ),
      );
      final origin = _box(scene, 'root').center;
      final spoke = _edge(scene, 'root', 'branch').curves.single;
      expect(spoke.start, origin);
      expect(spoke.isLine, true);
      final c = _edge(scene, 'branch', 'a').curves.single;
      expect(c.start, spoke.end);
      expect(c.isLine, false);
      final u = c.start - origin, v = c.end - origin;
      final mid = (u.distance + v.distance) / 2;
      expect((c.c1 - origin - u * (mid / u.distance)).distance, lessThan(1e-6));
      expect((c.c2 - origin - v * (mid / v.distance)).distance, lessThan(1e-6));
      await scene.close(tester);
    }
  });

  testWidgets('Fishbone shares a horizontal spine and turns vertically inside each rib', (tester) async {
    final scene = await showTree(
      tester,
      layout: TreeFishboneLayout<String>(fitMode: TreeFitMode.none, rootToFirstRibGap: 4, ribGap: 95),
    );
    final top = _edge(scene, 'root', 'branch').curves;
    final bottom = _edge(scene, 'root', 'other').curves;
    expect(top, hasLength(2));
    expect(top.first, bottom.first);
    expect(top.first.end.dy, top.first.start.dy);
    expect(top.first.end.dx, greaterThan(top.first.start.dx));
    expect(top.last.end.dy, lessThan(top.first.end.dy));
    expect(bottom.last.end.dy, greaterThan(top.first.end.dy));
    final twig = _edge(scene, 'branch', 'a').curves;
    expect(twig, hasLength(3));
    expect(twig.first.start.dx, twig.first.end.dx);
    expect(twig[1].start.dy, twig[1].end.dy);
    expect(twig.last.start.dx, twig.last.end.dx);
    await scene.close(tester);
  });

  testWidgets('Mark, layout and per-edge overrides retain their precedence and geometry', (tester) async {
    final scene = await showTree(
      tester,
      tree: star(2),
      layout: TreeIndentedLayout<String>(lineStyle: const StepLineStyle.after()),
      lineStyle: const NormalLineStyle(),
      shape: ShapeSpec.rect,
    );
    final edge = scene.view.renderData!.unmodifiedEdges.first;
    expect(edge.shape, isA<LineShape>());
    await edge.syncShape(
      scene.view,
      lineStyle: const TreeLinkStyle(TreeLink.cubic, anchor: EdgeAnchorMode.directionSide),
    );
    final c = (edge.shape as TreeEdgeShape).curves.single;
    expect(c.start, _box(scene, 'root').centerRight);
    expect(c.end, _box(scene, edge.to.data).centerLeft);
    await scene.close(tester);
  });
}
