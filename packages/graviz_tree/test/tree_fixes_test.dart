import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/gestures.dart' show PointerDownEvent;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';
import 'package:graviz_tree/src/layout/treemap/pack.dart' show Enclose, PackCircle;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'layout_algorithm_test.dart' show callback, chain, runtime, star, view;
import 'support/tree_scene.dart';

void main() {
  const json = '[{"id":2,"parentId":1},{"id":"1"},{"id":3,"parentId":"2"}]';
  test('Numeric and mixed IDs work in unordered rows, duplicate and missing IDs still fail', () {
    final tree = treeFromJson(json, builder: mapTreeDataBuilder);
    expect(treeNodes(tree).map(mapTreeNodeIdGetter('id')), ['1', '2', '3']);
    expect(() => treeFromJson('[{"id":2},{"id":"2"}]', builder: mapTreeDataBuilder), throwsStateError);
    expect(() => treeFromJson('[{"id":2,"parentId":1}]', builder: mapTreeDataBuilder), throwsStateError);
  });

  test('Large JSON uses the supplied worker and preserves tree lookup and custom builders', () async {
    final manager = IsolateManager();
    addTearDown(manager.dispose);
    final provider = jsonTreeData(json, idKey: 'id', isolateThreshold: 0, isolateManager: manager);
    addTearDown(provider.dispose);
    final tree = await provider.buildTree();
    expect(manager.isStarted, true);
    expect(tree.getNode(tree.root!.data), same(tree.root));
    expect(tree.root!.firstChild.firstChild.data['id'], 3);
    var calls = 0;
    final custom = JsonTreeDataProvider<String>(
      json,
      idGetter: nodeId,
      builder: (row, parent) {
        calls++;
        return row["id"].toString();
      },
      isolateThreshold: 1,
      isolateManager: manager,
    );
    addTearDown(custom.dispose);
    expect((await custom.buildTree()).root!.firstChild.data, '2');
    expect(calls, 3);
  });

  testWidgets('A stale async drill cannot complete a newer layout on the same runtime', (tester) async {
    final scene = await showTree(tester);
    final mark = TreeMapMark<String>(
      dataProvider: ConstTreeDataProvider(scene.tree, idGetter: nodeId),
      transformLayout: RectTreeMapLayout<String>(layout: const SquareLayout(), valueFun: (_) => 1),
      drillController: TreeDrillController(initialRoot: scene.node('branch')),
    );
    final probe = _DrillProbe(scene.context, mark)..renderData = scene.view.renderData;
    probe.startLayout();
    mark.drillController.setRoot(scene.node('root'));
    probe.startLayout();
    expect(probe.pending, hasLength(2));
    probe.pending.first.complete();
    await tester.pump();
    expect(probe.committed, isEmpty);
    probe.pending.last.complete();
    await tester.pump();
    expect(probe.committed, [1]);
    probe.renderData = null;
    probe.dispose();
    mark.dataProvider.dispose();
    await scene.close(tester);
  });

  test('HTTP transport and status errors reach the caller', () async {
    final provider = HttpTreeDataProvider.rows('https://example.invalid/tree');
    addTearDown(provider.dispose);
    await http.runWithClient(() async {
      await expectLater(
        provider.buildTree(),
        throwsA(isA<http.ClientException>().having((e) => e.message, 'status', contains('503'))),
      );
    }, () => MockClient((_) async => http.Response('', 503)));
    final error = http.ClientException('offline');
    await http.runWithClient(() async {
      await expectLater(provider.buildTree(), throwsA(same(error)));
    }, () => MockClient((_) async => throw error));
  });

  test('HTTP auto-detection passes numeric JSON rows to the configured worker', () async {
    final manager = IsolateManager();
    addTearDown(manager.dispose);
    final provider = HttpTreeDataProvider.rows(
      'https://example.invalid/tree',
      isolateManager: manager,
      isolateThreshold: 0,
    );
    addTearDown(provider.dispose);
    await http.runWithClient(() async {
      final tree = await provider.buildTree();
      expect(manager.isStarted, true);
      expect(tree.root!.firstChild.data['id'], 2);
    }, () => MockClient((_) async => http.Response(json, 200)));
  });

  test('Enclosures handle coincident, nested and nearly collinear circles', () {
    final a = PackCircle(0, 0, 4);
    final b = PackCircle(0, 0, 2);
    expect(Enclose.encloseBasis2(a, b).r, 4);
    expect(Enclose.encloseBasis2(a, a).x, 0);
    for (final epsilon in [0.0, 1e-15, 1e-10]) {
      final c = PackCircle(3, epsilon, 1);
      final d = PackCircle(9, 0, 2);
      final e = Enclose.encloseBasis3(a, c, d);
      expect(e.r, closeTo(7.5, 1e-8));
      expect(Enclose.enclosesWeakAll(e, [a, c, d]), true);
    }
  });

  test('All treemap tiles respect custom order without modifying the shared tree', () {
    final tree = star(3);
    final before = List.of(tree.root!.children);
    for (final tile in <RectTreeMapChildLayout<String>>[
      const BinaryLayout(),
      const DiceLayout(),
      const SliceLayout(),
      const SliceDiceLayout(),
      const SquareLayout(),
      const ResquareLayout(),
    ]) {
      final layout = RectTreeMapLayout<String>(
        layout: tile,
        round: false,
        valueFun: (node) => double.parse(node.data) + 1,
        sortFun: (a, b) => a.data.compareTo(b.data),
      );
      final rt = runtime(tree, layout);
      layout.onLayout(view(rt), rt, callback());
      expect(rt[before.first].left, 0, reason: '$tile');
      expect(rt[before.first].top, 0, reason: '$tile');
      expect(tree.root!.children, before);
    }
    final pack = PackLayout<String>((d) => double.parse(d), paddingFun: (_) => 0);
    final rt = runtime(tree, pack);
    pack.onLayout(view(rt), rt, callback());
    expect(tree.root!.children, before);
    tree.add('2', 'deep');
    final radial = TreeRadialLayout<String>();
    final rr = runtime(tree, radial);
    radial.onLayout(view(rr), rr, callback());
    expect(tree.root!.children, before);
  });

  test('Shared runtime drops removed, reparented and retired cross edges', () {
    final tree = sampleTree();
    final layout = TidyTreeLayout<String>.uniform(fitMode: TreeFitMode.none);
    final rt = runtime(tree, layout);
    layout.onLayout(view(rt), rt, callback());
    final a = tree.getNode('a')!;
    final b = tree.getNode('b')!;
    final other = tree.getNode('other')!;
    rt.edgeOf(a, other);
    final retired = rt.edgeMap[a]![other]!;
    tree.moveNode('a', 'other');
    tree.remove('b');
    layout.onLayout(view(rt), rt, callback());
    expect(rt.unmodifiedEdges, hasLength(3));
    expect(rt.edgeMap[other]!.keys, contains(a));
    expect(rt.unmodifiedEdges.any((edge) => edge.to == b), false);
    expect(retired.attr, isNull);
    expect(rt.edgesWithin({a, other}), hasLength(1));
    tree.clear();
    layout.onLayout(view(rt), rt, callback());
    expect(rt.edgeMap, isEmpty);
    expect(rt.unmodifiedEdges, isEmpty);
  });

  test('Same-tree selection skips indexing until a revision change', () {
    final tree = sampleTree();
    var calls = 0;
    final model = TreeSelectionModel(
      tree,
      nodeIdGetter: (node) {
        calls++;
        return node.data;
      },
    );
    addTearDown(model.dispose);
    model.add(nodes: [tree.getNode('branch')!], scope: TreeSelectionScope.subtree);
    calls = 0;
    expect(model.bindTree(tree), false);
    expect(calls, 0);
    tree.moveNode('a', 'other');
    expect(model.bindTree(tree, revision: 1), true);
    expect(model.selectedIds, {'branch', 'b'});
    calls = 0;
    expect(model.bindTree(tree, revision: 1), false);
    expect(calls, 0);
  });

  test('Iterative layouts handle a 6000-level chain and retain finite coordinates', () {
    final tree = chain(6000);
    for (final layout in <RectTreeLayout<String>>[
      TidyTreeLayout.uniform(fitMode: TreeFitMode.none),
      TidyTreeLayout.layered(),
      TreeMindMapLayout(),
      TreeFishboneLayout(),
      TidyTreeLayout.nonLayered(),
      ClusterLayout(),
      TreeRadialLayout(),
    ]) {
      final rt = runtime(tree, layout);
      layout.onLayout(view(rt), rt, callback());
      expect(rt[tree.getNode('5999')!].center.isFinite, true, reason: '$layout');
      expect(rt.unmodifiedEdges, hasLength(5999));
    }
  });

  testWidgets('Pack drill roots are centered independently of the original parent', (tester) async {
    final scene = await showTree(tester, layout: PackLayout<String>((_) => 1, paddingFun: (_) => 0));
    final branch = scene.node('branch');
    scene.view.mark.drillController.drillTo(branch);
    await tester.pumpAndSettle();
    final attr = scene.view.renderData![branch] as PackLayoutAttr;
    expect(Offset(attr.x, attr.y), const Offset(200, 150));
    expect(attr.r, 150);
    expect(scene.view.renderData!.vertexElementList, hasLength(3));
    scene.view.mark.drillController.drillUp();
    await tester.pumpAndSettle();
    expect(scene.view.renderData!.vertexElementList, hasLength(5));
    await scene.close(tester);
  });

  testWidgets('Expansion overrides use identity lookups in the hot path', (tester) async {
    var calls = 0;
    final expansion = TreeExpansionController<String>(
      nodeIdGetter: (node) {
        calls++;
        return node.data;
      },
    );
    addTearDown(expansion.dispose);
    final tree = sampleTree();
    expansion.collapse(tree.getNode('branch')!);
    final scene = await showTree(
      tester,
      tree: tree,
      layout: TidyTreeLayout.uniform(fitMode: TreeFitMode.none),
      expansion: expansion,
    );
    calls = 0;
    for (var i = 0; i < 100; i++) {
      expect(scene.view.renderData!.childrenOf(tree.root!), hasLength(2));
      expect(scene.view.renderData!.childrenOf(scene.node('branch')), isEmpty);
    }
    expect(calls, 0);
    await scene.close(tester);
  });

  testWidgets('Mark style takes priority and directionSide ports honor node dimensions', (tester) async {
    final scene = await showTree(
      tester,
      layout: TidyTreeLayout<String>.uniform(
        direction: Direction.ltr,
        fitMode: TreeFitMode.none,
        nodeSize: const Size(20, 10),
        lineStyle: const StepLineStyle.before(),
      ),
      shape: ShapeSpec.rect,
      lineStyle: const TreeLinkStyle(TreeLink.cubic, anchor: EdgeAnchorMode.directionSide),
    );
    final edge = scene.view.renderData!.edgeMap[scene.node('root')]![scene.node('branch')]!;
    final shape = edge.shape as TreeEdgeShape;
    final curve = shape.curves.single;
    expect(curve.start, scene.element('root').boundary.asRect.centerRight);
    expect(curve.end, scene.element('branch').boundary.asRect.centerLeft);
    expect(curve.c1.dy, curve.start.dy);
    expect(curve.c2.dy, curve.end.dy);
    expect(shape.pointAt(0.5).isFinite, true);
    expect(edge.pointAt(0.5), shape.pointAt(0.5));
    expect(edge.tangentAt(0.5), shape.tangentAt(0.5));
    expect(shape.tangentAt(0.5).distance, closeTo(1, 1e-5));
    await scene.close(tester);
  });

  testWidgets('Straight edges batch as lines and accept a small distance from the stroke', (tester) async {
    final scene = await showTree(tester, tree: chain(2), layout: TidyTreeLayout<String>.uniform(fitMode: TreeFitMode.none));
    final edge = scene.view.renderData!.unmodifiedEdges.single;
    final line = edge.shape as LineShape;
    final mid = (line.start + line.end) * 0.5;
    expect(edge.pointAt(0.5), mid);
    expect(edge.tangentAt(0.5), const Offset(0, 1));
    expect(edge.contains(mid + const Offset(2, 0)), true);
    expect(edge.contains(mid + const Offset(8, 0)), false);
    await scene.close(tester);
  });

  testWidgets('Spatial queries honor a large custom edge hit slop', (tester) async {
    final scene = await showTree(
      tester,
      tree: chain(2),
      layout: TidyTreeLayout<String>.uniform(fitMode: TreeFitMode.none),
      lineStyle: const TreeLinkStyle(TreeLink.straight, hitSlop: 12),
    );
    final edge = scene.view.renderData!.unmodifiedEdges.single;
    final line = edge.shape as LineShape;
    final mid = (line.start + line.end) * 0.5;
    expect(scene.view.hitTestElements(mid + const Offset(10, 0)), contains(edge));
    expect(scene.view.hitTestElements(mid + const Offset(14, 0)), isNot(contains(edge)));
    await scene.close(tester);
  });

  test('All link routes are continuous and finite, including radial antipodes', () {
    for (final kind in TreeLink.values) {
      final style = TreeLinkStyle(kind, cornerRadius: 5);
      for (final b in [const Offset(50, 50), const Offset(-50, 0)]) {
        final curves = style.route(const Offset(10, 0), b);
        expect(curves.last.end, b);
        var previous = const Offset(10, 0);
        for (final c in curves) {
          expect((c.start - previous).distance, lessThan(1e-6));
          expect(c.c1.isFinite && c.c2.isFinite, true);
          previous = c.end;
        }
      }
    }
    const clip = TreeLinkStyle(TreeLink.straight, anchor: EdgeAnchorMode.boundaryClip);
    final clipped = clip.endpoint(Offset.zero, const Offset(10, 10), const Size(20, 10), true, true, true);
    expect(clipped.dx, closeTo(5 / math.sqrt(2), 1e-6));
    expect(
      clip.endpoint(Offset.zero, const Offset(1, 1), const Size(20, 10), true, true, true),
      const Offset(0.5, 0.5),
    );
  });

  testWidgets('A merged path runs from child to ancestor and down to the opposite branch', (tester) async {
    final interaction = TreePathHighlightInteraction<String>(
      dimOthers: false,
      pathStyle: const PaintStyle.stroke(strokeWidth: 3),
      pathDecoration: const TreeLinkStyle(TreeLink.straight, halo: Color(0x3300aaff), endMarker: TreeMarker.arrow),
      dash: const [5, 3],
    );
    final scene = await showTree(
      tester,
      layout: TidyTreeLayout<String>.uniform(fitMode: TreeFitMode.none),
      interactions: [interaction],
    );
    interaction.showPath(scene.view, scene.node('a'), scene.node('other'));
    final merged = MergedTreePathShape.fromNodes(scene.view.renderData!, interaction.path);
    expect(merged.curves.first.start, scene.element('a').boundary.boxCenter);
    expect(merged.curves.last.end, scene.element('other').boundary.boxCenter);
    for (var i = 1; i < merged.curves.length; i++) {
      expect(merged.curves[i].start, merged.curves[i - 1].end);
    }
    expect((merged.pointAt(1) - merged.curves.last.end).distance, lessThan(0.001));
    merged.dispose();
    interaction.setDashOffset(2);
    await tester.pumpAndSettle();
    interaction.clear();
    await scene.close(tester);
  });

  testWidgets('A card badge expands its own branch only when tapped inside the badge', (tester) async {
    final expansion = TreeExpansionController<String>(nodeIdGetter: nodeId, initialDepth: 1);
    addTearDown(expansion.dispose);
    final interaction = TreeExpandCollapseInteraction<String>.badge();
    final scene = await showTree(
      tester,
      expansion: expansion,
      interactions: [interaction],
      layout: TreeMindMapLayout<String>(nodeSize: const Size(100, 40), fitMode: TreeFitMode.none),
      shape: TreeNodeShapeSpec<String>(TreeNodeKind.card, title: nodeId, subtitle: (_) => 'team', collapseBadge: true),
    );
    final shape = scene.element('branch').shape as TreeNodeShape;
    expect(shape.hiddenChildren, 2);
    interaction.onTap(scene.context, scene.event('branch'));
    expect(expansion.isExpanded(scene.node('branch')), false);
    final point = scene.view.localToGlobal(shape.badgeCenter, includeScroll: true);
    interaction.onTap(
      scene.context,
      GestureEvent(
        type: GestureType.tap,
        rawEvent: PointerDownEvent(position: point),
      ),
    );
    await tester.pumpAndSettle();
    expect(expansion.isExpanded(scene.node('branch')), true);
    expect(scene.view.renderData!.vertexElementList, hasLength(5));
    await scene.close(tester);
  });

  test('TidyTreeLayout modes honor the shared size function', () {
    for (final mode in TidyTreeMode.values) {
      final layout = TidyTreeLayout<String>(mode: mode, fitMode: TreeFitMode.none, sizeFun: (_) => const Size(19, 32));
      final tree = chain(2);
      final rt = runtime(tree, layout);
      layout.onLayout(view(rt), rt, callback());
      expect(rt[tree.root!].size, const Size(19, 32));
    }
  });

  testWidgets('Leaf-only filtering leaves structural paths visible, including at the depth limit', (tester) async {
    final scene = await showTree(
      tester,
      layout: TidyTreeLayout<String>.layered(),
      onlyDrawLeaf: true,
      maxVisibleDepth: 1,
    );
    final rt = scene.view.renderData!;
    expect(rt.vertexElementList, hasLength(2));
    expect(rt.edgeElementList, hasLength(2));
    expect(scene.view.isDrawableNode(scene.node('root')), false);
    expect(scene.view.isDrawableNode(scene.node('branch')), true);
    expect(scene.view.isDrawableNode(scene.node('a')), false);
    await scene.close(tester);
  });
}

class _DrillProbe extends TreeMapView<String> {
  _DrillProbe(super.context, super.mark);

  final pending = <Completer<void>>[];
  final committed = <int>[];

  @override
  double get width => 400;
  @override
  double get height => 300;

  void startLayout() => onLayoutData(renderData!, LayoutReason.other);

  @override
  LayoutCallback createLayoutCallback(LayoutReason reason) {
    final index = pending.length;
    final gate = Completer<void>();
    pending.add(gate);
    return LayoutCallback(
      onRepaint: () {},
      onLayoutEnd: () => committed.add(index),
      onRebuildNodesShape: () => gate.future,
      onUpdateNodesShapePosition: null,
      onLayoutError: (error, stack) => Error.throwWithStackTrace(error, stack),
    );
  }
}
