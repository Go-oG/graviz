import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import 'layout_algorithm_test.dart' show callback, chain, runtime, star, view;
import 'support/tree_scene.dart';

void main() {
  test('Uniform tidy respects viewport fitting and preserves fixed gaps for none', () {
    final tree = star(2);
    for (final mode in TreeFitMode.values) {
      final layout = TidyTreeLayout<String>(
        mode: TidyTreeMode.uniform,
        fitMode: mode,
        nodeGap: 17,
        levelGap: 31,
        padding: 10,
      );
      final rt = runtime(tree, layout);
      for (final size in [const Size(320, 200), const Size(200, 320)]) {
        layout.onLayout(view(rt, size), rt, callback());
        final root = rt[tree.root!].center;
        final a = rt[tree.root!.firstChild].center;
        final b = rt[tree.root!.lastChild].center;
        final span = Offset(b.dx - a.dx, a.dy - root.dy);
        switch (mode) {
          case TreeFitMode.contain:
            expect(span, const Offset(180, 180));
          case TreeFitMode.stretch:
            expect(span, Offset(size.width - 20, size.height - 20));
          case TreeFitMode.none:
            expect(span, const Offset(17, 31));
        }
      }
    }
  });

  test('Overlapping side and boundary ports cannot reverse an edge in either direction', () {
    const side = TreeLinkStyle(TreeLink.elbow, anchor: EdgeAnchorMode.directionSide);
    expect(
      side.endpoint(
        Offset.zero,
        const Offset(60, 0),
        const Size(100, 20),
        true,
        true,
        false,
        otherSize: const Size.square(10),
      ),
      const Offset(50, 0),
    );
    for (final anchor in [EdgeAnchorMode.directionSide, EdgeAnchorMode.boundaryClip]) {
      final style = TreeLinkStyle(TreeLink.cubic, anchor: anchor);
      for (final horizontal in [true, false]) {
        for (final circle in [true, false]) {
          for (final delta in [Offset.zero, const Offset(8, 6), const Offset(-8, -6)]) {
            final a = style.endpoint(Offset.zero, delta, const Size(40, 30), true, horizontal, circle);
            final b = style.endpoint(delta, Offset.zero, const Size(20, 16), false, horizontal, circle);
            final mid = delta * 0.5;
            if (anchor == EdgeAnchorMode.boundaryClip) {
              expect(a, mid);
              expect(b, mid);
            } else {
              expect(a, horizontal ? Offset(mid.dx, 0) : Offset(0, mid.dy));
              expect(b, horizontal ? Offset(mid.dx, delta.dy) : Offset(delta.dx, mid.dy));
            }
          }
        }
      }
    }
  });

  test('Tapered paths keep their width at zero curvature and continue around merged corners', () {
    const style = TreeLinkStyle(TreeLink.tapered, curvature: 0, startWidth: 16, endWidth: 8, hitSlop: 0);
    final curves = style.route(Offset.zero, const Offset(80, 0));
    final shape = TreeEdgeShape(curves, linkStyle: style);
    addTearDown(shape.dispose);
    expect(shape.contains(const Offset(40, 5)), true);
    expect(shape.contains(const Offset(40, 7)), false);
    final merged = MergedTreePathShape([
      ...curves,
      CurveUtil.ofLine(const Offset(80, 0), const Offset(80, 0)),
      CurveUtil.ofLine(const Offset(80, 0), const Offset(80, 80)),
    ], linkStyle: style);
    addTearDown(merged.dispose);
    expect(merged.contains(const Offset(40, 6.5)), true);
    expect(merged.contains(const Offset(84, 40)), true);
    expect(merged.contains(const Offset(86, 40)), false);
    final empty = TreeEdgeShape(const [], linkStyle: const TreeLinkStyle(TreeLink.tapered));
    addTearDown(empty.dispose);
    expect(empty.contains(Offset.zero), false);
    expect(empty.pointAt(0), Offset.zero);
    expect(empty.tangentAt(1), Offset.zero);
  });

  testWidgets('An explicit straight line overrides the mark and an empty dash inherits its pattern', (tester) async {
    final scene = await showTree(
      tester,
      tree: chain(2),
      layout: TidyTreeLayout<String>.uniform(fitMode: TreeFitMode.none),
      lineStyle: const TreeLinkStyle(TreeLink.cubic),
      dash: const [6, 3],
    );
    final edge = scene.view.renderData!.unmodifiedEdges.single;
    expect(edge.shape, isA<TreeEdgeShape>());
    expect(edge.shape.dash, [6, 3]);
    for (final straight in [const NormalLineStyle(), NormalLineStyle()]) {
      await edge.syncShape(scene.view, dash: const [], lineStyle: straight);
      expect(edge.shape, isA<LineShape>());
      expect(edge.shape.dash, [6, 3]);
    }
    await edge.syncShape(scene.view, dash: const [2, 1]);
    expect(edge.shape, isA<TreeEdgeShape>());
    expect(edge.shape.dash, [2, 1]);
    await scene.close(tester);
  });

  testWidgets('A visible provider runs one layout per expand or collapse', (tester) async {
    final expansion = TreeExpansionController<String>(nodeIdGetter: nodeId);
    addTearDown(expansion.dispose);
    final provider = VisibleTreeDataProvider(sampleTree(), expansionController: expansion);
    final layout = _CountingLayout();
    final scene = await showTree(tester, source: provider, layout: layout);
    for (final count in [3, 5]) {
      final version = scene.view.interactionVersion;
      layout.calls = 0;
      expansion.toggle(scene.node('branch'));
      expect(scene.view.interactionVersion, greaterThan(version));
      await tester.pumpAndSettle();
      expect(layout.calls, 1);
      expect(scene.view.renderData!.vertexElementList, hasLength(count));
    }
    await scene.close(tester);
  });

  testWidgets('Drilled node-link layouts start at level zero and stop at the relative depth limit', (tester) async {
    for (final layout in <RectTreeLayout<String>>[
      TidyTreeLayout.uniform(),
      TidyTreeLayout.layered(),
      TidyTreeLayout.nonLayered(),
      TreeRadialLayout(),
      TreeRadialLayout(useTidy: true),
      ClusterLayout(),
      ClusterLayout(alignLeaves: false),
      TreeMindMapLayout(),
      TreeFishboneLayout(),
      TreeIndentedLayout(),
    ]) {
      final tree = sampleTree()..add('a', 'deeper');
      final branch = tree.getNode('branch')!;
      final drill = TreeDrillController(initialRoot: branch);
      final scene = await showTree(
        tester,
        tree: tree,
        layout: layout,
        maxVisibleDepth: 1,
        drill: drill,
        lineStyle: const TreeLinkStyle(TreeLink.cubic),
      );
      final rt = scene.view.renderData!;
      expect(rt.visibleNodes.map(nodeId), ['branch', 'a', 'b'], reason: '$layout');
      expect(rt.isLayoutNode(tree.root!), false);
      expect(rt.isLayoutNode(scene.node('deeper')), false);
      expect(rt.unmodifiedEdges, hasLength(2));
      expect(rt.unmodifiedEdges.every((e) => identical(e.from, branch) && (e.shape as TreeEdgeShape).depth == 0), true);
      final center = scene.element('branch').boundary.boxCenter;
      if (layout is TreeRadialLayout) expect(center, const Offset(200, 150));
      for (final child in branch.children) {
        final position = rt.element(child)!.boundary.boxCenter;
        expect(position.isFinite, true);
        expect(position, isNot(center));
      }
      await scene.close(tester);
      drill.dispose();
    }
  });

  testWidgets('Visible rows and collapse badges follow the current root, including after drill up', (tester) async {
    final tree = sampleTree()..add('a', 'deep');
    final branch = tree.getNode('branch')!;
    final drill = TreeDrillController(initialRoot: branch);
    addTearDown(drill.dispose);
    final expansion = TreeExpansionController<String>(nodeIdGetter: nodeId)..collapse(branch);
    addTearDown(expansion.dispose);
    final layout = _CountingLayout();
    final scene = await showTree(
      tester,
      source: VisibleTreeDataProvider(tree, expansionController: expansion, maxVisibleDepth: 1),
      drill: drill,
      layout: layout,
      shape: const TreeNodeShapeSpec<String>(TreeNodeKind.card, collapseBadge: true),
    );
    expect(scene.view.renderData!.vertexNodeMap.keys, [branch]);
    expect(layout.calls, 1);
    expect((scene.element('branch').shape as TreeNodeShape).hiddenChildren, 2);
    expansion.expand(branch);
    expansion.collapse(scene.node('a'));
    await tester.pumpAndSettle();
    expect(scene.view.renderData!.vertexNodeMap.keys.map(nodeId), ['branch', 'a', 'b']);
    expect((scene.element('a').shape as TreeNodeShape).hiddenChildren, 0);
    layout.calls = 0;
    drill.drillTo(scene.node('a'));
    await tester.pumpAndSettle();
    expect(layout.calls, 1);
    expect((scene.element('a').shape as TreeNodeShape).hiddenChildren, 1);
    drill.drillUp();
    await tester.pumpAndSettle();
    expect(scene.view.renderData!.vertexNodeMap.keys.map(nodeId), ['branch', 'a', 'b']);
    await scene.close(tester);
  });

  test('Empty radial trees have no link origin', () {
    final layout = TreeRadialLayout<String>();
    final rt = runtime(Tree<String>(), layout);
    expect(layout.linkOrigin(rt), isNull);
    layout.onLayout(view(rt), rt, callback());
    expect(rt.unmodifiedEdges, isEmpty);
  });

  test('Shared visible rows are deduplicated and only follow attached drill controllers', () async {
    final tree = sampleTree();
    final expansion = TreeExpansionController<String>(nodeIdGetter: nodeId);
    final whole = TreeDrillController<String>();
    final branch = TreeDrillController(initialRoot: tree.getNode('branch'));
    final provider = VisibleTreeDataProvider(tree, expansionController: expansion, maxVisibleDepth: 1);
    addTearDown(expansion.dispose);
    addTearDown(whole.dispose);
    addTearDown(branch.dispose);
    addTearDown(provider.dispose);
    await provider.init();
    provider.attachDrillController(whole);
    provider.attachDrillController(branch);
    provider.attachDrillController(branch);
    expect(provider.value.map(nodeId), unorderedEquals(['root', 'branch', 'other', 'a', 'b']));
    provider.detachDrillController(branch);
    branch.drillTo(tree.getNode('a')!);
    expect(provider.value.map(nodeId), unorderedEquals(['root', 'branch', 'other', 'a']));
    provider.detachDrillController(branch);
    branch.drillUp();
    expect(provider.value.map(nodeId), ['root', 'branch', 'other']);
    provider.detachDrillController(whole);
  });

  test('A batch painter detaches its canvas after the last flush and can be rebound', () {
    final recorder = PictureRecorder();
    final batch = PrimitiveBatchPainter(Canvas2.from(() {}, Canvas(recorder)), Boundary.zero);
    batch.flush();
    batch.releaseCanvas();
    recorder.endRecording().dispose();
    expect(() => batch.canvas, throwsStateError);
    final next = PictureRecorder();
    final canvas = Canvas2.from(() {}, Canvas(next));
    batch.reset(canvas, Boundary.zero);
    expect(batch.canvas, same(canvas));
    batch.releaseCanvas();
    next.endRecording().dispose();
  });

  testWidgets('Resize reuses identity lookups, stable edge views and resolved expansion', (tester) async {
    var lookups = 0;
    final tree = sampleTree();
    final provider = ConstTreeDataProvider<String>(
      tree,
      idGetter: (n) {
        lookups++;
        return n.data;
      },
    );
    final expansion = _CountingExpansion();
    addTearDown(expansion.dispose);
    final layout = TidyTreeLayout<String>.uniform(fitMode: TreeFitMode.none);
    final scene = await showTree(tester, source: provider, layout: layout, expansion: expansion);
    final rt = scene.view.renderData! as TreeLayoutRuntime<String, Rect2LayoutAttr, LineLayoutAttr>;
    final branch = scene.node('branch');
    expect(rt.nodeOfId('branch'), same(branch));
    final nodes = rt.renderNodes;
    final edges = rt.unmodifiedEdges;
    lookups = 0;
    expansion.resolutions = 0;
    layout.onLayout(view(rt, const Size(650, 200)), rt, callback());
    expect(rt.renderNodes, same(nodes));
    expect(rt.unmodifiedEdges, same(edges));
    expect(rt.nodeOfId('branch'), same(branch));
    expect(lookups, 0);
    expect(expansion.resolutions, 0);
    final next = layout.invert(scene.context, scene.view.mark, tree, rt.vertexNodeMap.values.toList(), rt);
    expect(next.nodeOfId('branch'), same(branch));
    expect(next.childrenOf(branch), hasLength(2));
    expect(lookups, 0);
    expect(expansion.resolutions, 0);
    next.vertexNodeMap.remove(branch);
    expect(next.nodeOfId('branch'), isNull);
    expect(rt.nodeOfId('branch'), same(branch));
    tree.moveNode('a', 'other');
    layout.onLayout(view(rt), rt, callback());
    expect(rt.visibleNodes.map(nodeId), ['root', 'branch', 'b', 'other', 'a']);
    expect(rt.edgeMap[branch]!.keys.map(nodeId), ['b']);
    await scene.close(tester);
  });

  testWidgets('Header text occupies separate bands and dash geometry refreshes only on change', (tester) async {
    final scene = await showTree(
      tester,
      tree: chain(1),
      layout: TidyTreeLayout<String>.uniform(fitMode: TreeFitMode.none, nodeSize: const Size(120, 64)),
      shape: TreeNodeShapeSpec<String>(TreeNodeKind.header, title: (_) => 'Title', subtitle: (_) => 'Body'),
    );
    final node = scene.element('0').shape as TreeNodeShape;
    final recorder = PictureRecorder();
    final canvas = _ProbeCanvas(Canvas(recorder));
    node.dash = const [3, 2];
    const style = PaintStyle(fillColor: Color(0xffffffff));
    node.draw(canvas, null, style);
    final top = node.frame.top;
    expect(canvas.textCenters, [top + 12, top + 44]);
    node.draw(canvas, null, style);
    expect(canvas.strokes.last, same(canvas.strokes.first));
    node.dash = const [5, 2];
    node.draw(canvas, null, style);
    expect(canvas.strokes.last, isNot(same(canvas.strokes.first)));
    recorder.endRecording().dispose();
    await scene.close(tester);
  });

  testWidgets('Automatic text contrasts with the canvas, fill and header and follows style changes', (tester) async {
    final scene = await showTree(tester, tree: chain(1), layout: TidyTreeLayout<String>.uniform(fitMode: TreeFitMode.none));
    const white = Color(0xffffffff);
    const black = Color(0xff000000);
    final desc = ShapeDesc(element: scene.element('0'), boundary: RectBoundary.fromLTWH(0, 0, 100, 60));
    await tester.runAsync(() async {
      Future<bool> hasInk(Shape node, Color fill, Color ink, {int top = 4, int bottom = 56}) async {
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder)..drawColor(white, BlendMode.src);
        node.draw(Canvas2.from(() {}, canvas), null, PaintStyle.fill(fillColor: fill));
        final picture = recorder.endRecording();
        final image = await picture.toImage(100, 60);
        picture.dispose();
        final bytes = (await image.toByteData())!;
        image.dispose();
        final expected = ((ink.toARGB32() & 0xffffff) << 8) | 0xff;
        for (var y = top; y < bottom; y++) {
          for (var x = 12; x < 88; x++) {
            final rgba = bytes.getUint32((100 * y + x) * 4);
            if (rgba == expected) return true;
          }
        }
        return false;
      }

      for (final kind in [TreeNodeKind.card, TreeNodeKind.pill, TreeNodeKind.rounded, TreeNodeKind.underline]) {
        final shape = TreeNodeShapeSpec<String>(kind, title: (_) => 'Test').build(scene.view, desc);
        expect(await hasInk(shape, white, black), true, reason: '$kind');
        expect(await hasInk(shape, black, kind == TreeNodeKind.underline ? black : white), true, reason: '$kind');
        shape.dispose();
      }
      final header = TreeNodeShapeSpec<String>(
        TreeNodeKind.header,
        title: (_) => 'A',
        subtitle: (_) => 'B',
        accent: black,
      ).build(scene.view, desc);
      expect(await hasInk(header, white, white, bottom: 20), true);
      expect(await hasInk(header, white, black, top: 28), true);
      header.dispose();
      const red = Color(0xffff0000);
      final custom = TreeNodeShapeSpec<String>(
        TreeNodeKind.card,
        title: (_) => 'Test',
        foreground: red,
      ).build(scene.view, desc);
      expect(await hasInk(custom, white, red), true);
      custom.dispose();
    });
    await scene.close(tester);
  });
}

class _ProbeCanvas extends Canvas2 {
  final strokes = <Path>[];
  final textCenters = <double>[];

  _ProbeCanvas(Canvas canvas) : super.from(() {}, canvas);

  @override
  void drawPath(Path path, Paint paint) {
    if (paint.style == PaintingStyle.stroke) strokes.add(path);
    super.drawPath(path, paint);
  }

  @override
  void drawParagraph(Paragraph paragraph, Offset offset) {
    textCenters.add(offset.dy + paragraph.height / 2);
    super.drawParagraph(paragraph, offset);
  }
}

class _CountingExpansion extends TreeExpansionController<String> {
  int resolutions = 0;

  _CountingExpansion() : super(nodeIdGetter: nodeId);

  @override
  bool Function(TreeNode<String>) resolveFor(Tree<String> tree, TreeNode<String>? Function(String) lookup) {
    resolutions++;
    return super.resolveFor(tree, lookup);
  }
}

class _CountingLayout extends TidyTreeLayout<String> {
  _CountingLayout() : super.uniform(fitMode: TreeFitMode.none);
  int calls = 0;

  @override
  void onLayout(
    CoreMarkView view,
    TreeLayoutRuntime<String, Rect2LayoutAttr, LineLayoutAttr> layout,
    LayoutCallback ref,
  ) {
    calls++;
    super.onLayout(view, layout, ref);
  }
}
