import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

import 'support/linked_layout.dart';

void main() {
  test('邻居遍历支持入边、出边、多跳、环和无向边', () {
    final graph = _graph();
    final selection = GSelectionModel(graph);
    addTearDown(selection.dispose);
    for (final (direction, hops, nodes, edges) in [
      (GTraversalDirection.outgoing, 1, {'a', 'b', 'c'}, {'ab', 'ac'}),
      (GTraversalDirection.incoming, 2, {'a', 'd', 'c'}, {'da', 'cd'}),
      (GTraversalDirection.outgoing, 2, {'a', 'b', 'c', 'd'}, {'ab', 'ac', 'bc', 'cd'}),
      (GTraversalDirection.both, 0, {'a'}, <String>{}),
      (GTraversalDirection.both, 10, {'a', 'b', 'c', 'd'}, {'ab', 'bc', 'ac', 'cd', 'da'}),
    ]) {
      final interaction = GNeighborsHighlightInteraction(
        selection: selection,
        direction: direction,
        hops: hops,
      );
      interaction.highlightNode(graph.vertexOf('a'));
      expect(_nodes(selection), nodes);
      expect(_edges(selection), edges);
      interaction.dispose();
    }
    graph.addEdge(id: 'be', fromVid: 'b', toVid: 'e', direct: false);
    final incoming = GNeighborsHighlightInteraction(
      selection: selection,
      direction: GTraversalDirection.incoming,
    );
    incoming.highlightNode(graph.vertexOf('b'));
    expect(_nodes(selection), {'a', 'b', 'e'});
    incoming.clear();
    expect(selection.isEmpty, true);
    incoming.dispose();
    expect(() => GNeighborsHighlightInteraction(selection: selection, hops: -1), throwsArgumentError);
  });

  test('最短路径支持边数、边权、方向、并行边和不可达节点', () {
    final graph = _graph();
    final selection = GSelectionModel(graph);
    addTearDown(selection.dispose);
    final unweighted = GPathHighlightInteraction(selection: selection);
    final weighted = GPathHighlightInteraction(selection: selection, useEdgeWeights: true);
    final incoming = GPathHighlightInteraction(
      selection: selection,
      direction: GTraversalDirection.incoming,
      useEdgeWeights: true,
    );
    addTearDown(unweighted.dispose);
    addTearDown(weighted.dispose);
    addTearDown(incoming.dispose);
    final a = graph.vertexOf('a');
    final c = graph.vertexOf('c');
    expect(unweighted.findPath(a, c)!.edges.map((edge) => edge.id), ['ac']);
    final result = weighted.showPath(a, c)!;
    expect(result.nodes.map((node) => node.id), ['a', 'b', 'c']);
    expect(result.edges.map((edge) => edge.id), ['ab', 'bc']);
    expect(result.cost, 4);
    expect(_nodes(selection), {'a', 'b', 'c'});
    expect(_edges(selection), {'ab', 'bc'});
    expect(incoming.findPath(c, a)!.cost, 4);
    expect(() => result.nodes.clear(), throwsUnsupportedError);
    expect(() => result.edges.clear(), throwsUnsupportedError);
    expect(weighted.findPath(a, a)!.cost, 0);
    expect(weighted.findPath(a, a)!.edges, isEmpty);
    expect(weighted.showPath(a, graph.vertexOf('e')), isNull);
    expect(_nodes(selection), {'a', 'e'});
    expect(_edges(selection), isEmpty);
    graph.addEdge(id: 'ab-short', fromVid: 'a', toVid: 'b', weight: 0.5);
    graph.edgeOf('bc').weight = 0;
    expect(weighted.findPath(a, c)!.cost, 0.5);
    expect(weighted.findPath(a, c)!.edges.first.id, 'ab-short');
    graph.addEdge(id: 'ce', fromVid: 'c', toVid: 'e', direct: false, weight: 1);
    expect(weighted.findPath(graph.vertexOf('e'), c)!.cost, 1);
  });

  for (final algorithm in GraphPathAlg.values) {
    test('${algorithm.name} 支持混合方向和相反边，返回原图对象且不修改原图', () {
      final graph =
          Graph<int, int>(
              directed: true,
              allowMultiEdge: false,
              vertices: [
                for (final id in ['a', 'b', 'c', 'd']) Vertex(id: id),
              ],
            )
            ..addEdge(id: 'ab', fromVid: 'a', toVid: 'b', weight: 4)
            ..addEdge(id: 'ba', fromVid: 'b', toVid: 'a', weight: 1)
            ..addEdge(id: 'bc', fromVid: 'b', toVid: 'c', direct: false, weight: 2)
            ..addEdge(id: 'cd', fromVid: 'c', toVid: 'd', weight: 3);
      final selection = GSelectionModel(graph);
      final both = GPathHighlightInteraction(
        selection: selection,
        algorithm: algorithm,
        direction: GTraversalDirection.both,
        useEdgeWeights: true,
      );
      final incoming = GPathHighlightInteraction(
        selection: selection,
        algorithm: algorithm,
        direction: GTraversalDirection.incoming,
        useEdgeWeights: true,
      );
      final calls = <String, int>{};
      final custom = GPathHighlightInteraction(
        selection: selection,
        algorithm: algorithm,
        direction: GTraversalDirection.both,
        edgeWeight: (edge) {
          calls.update(edge.id, (count) => count + 1, ifAbsent: () => 1);
          return edge.id == 'ab' ? 0.25 : edge.weight;
        },
      );
      addTearDown(selection.dispose);
      addTearDown(both.dispose);
      addTearDown(incoming.dispose);
      addTearDown(custom.dispose);
      final result = both.findPath(graph.vertexOf('a'), graph.vertexOf('d'))!;
      expect(result.cost, 6);
      expect(result.edges.map((edge) => edge.id), ['ba', 'bc', 'cd']);
      expect(result.nodes.map((node) => node.id), ['a', 'b', 'c', 'd']);
      for (final edge in result.edges) {
        expect(edge, same(graph.edgeOf(edge.id)));
      }
      for (final node in result.nodes) {
        expect(node, same(graph.vertexOf(node.id)));
      }
      final reversed = incoming.findPath(graph.vertexOf('d'), graph.vertexOf('a'))!;
      expect(reversed.cost, 9);
      expect(reversed.edges.map((edge) => edge.id), ['cd', 'bc', 'ab']);
      expect(reversed.nodes.map((node) => node.id), ['d', 'c', 'b', 'a']);
      expect(custom.findPath(graph.vertexOf('a'), graph.vertexOf('d'))!.cost, 5.25);
      expect(calls, {'ab': 1, 'ba': 1, 'bc': 1, 'cd': 1});
      expect(graph.edgeIterator.map((edge) => edge.weight), [4, 1, 2, 3]);
      expect(graph.edgeIterator.map((edge) => edge.directed), [true, true, false, true]);
      expect(graph.traversableEdges('d'), isEmpty);
      expect(graph.edgeCount, 4);
      final unweighted = GPathHighlightInteraction(selection: selection, algorithm: algorithm);
      addTearDown(unweighted.dispose);
      expect(unweighted.findPath(graph.vertexOf('a'), graph.vertexOf('d'))!.cost, 3);
      final sameNode = unweighted.findPath(graph.vertexOf('a'), graph.vertexOf('a'))!;
      expect(sameNode.nodes.single, same(graph.vertexOf('a')));
      expect(sameNode.edges, isEmpty);
      expect(sameNode.cost, 0);
      expect(unweighted.findPath(graph.vertexOf('d'), graph.vertexOf('a')), isNull);
    });
  }

  for (final algorithm in GraphPathAlg.values) {
    test('${algorithm.name} 的负权支持、负环检测与原图隔离', () {
      const sourceId = r'$_johnson_$';
      final graph =
          Graph<int, int>(
              directed: true,
              vertices: [
                for (final id in [sourceId, 'b', 'c', 'isolated']) Vertex(id: id),
              ],
            )
            ..addEdge(id: r'$$_johnson_$_b$', fromVid: sourceId, toVid: 'c', weight: -3)
            ..addEdge(id: 'ab', fromVid: sourceId, toVid: 'b', weight: 4)
            ..addEdge(id: 'bc', fromVid: 'b', toVid: 'c', direct: false, weight: 5);
      final selection = GSelectionModel(graph);
      final path = GPathHighlightInteraction(
        selection: selection,
        algorithm: algorithm,
        useEdgeWeights: true,
      );
      addTearDown(selection.dispose);
      addTearDown(path.dispose);
      final start = graph.vertexOf(sourceId);
      final end = graph.vertexOf('b');
      if (!algorithm.supportNegativeWeight) {
        expect(() => path.findPath(start, end), throwsArgumentError);
        return;
      }
      final result = path.showPath(start, end)!;
      expect(result.cost, 2);
      expect(result.nodes.map((node) => node.id), [sourceId, 'c', 'b']);
      expect(result.edges.first, same(graph.edgeIterator.first));
      expect(result.edges.last, same(graph.edgeOf('bc')));
      expect(graph.hasVertex(sourceId), true);
      expect(graph.vertexCount, 4);
      expect(graph.edgeIterator.map((edge) => edge.weight), [-3, 4, 5]);
      expect(path.findPath(graph.vertexOf('isolated'), start), isNull);
      final both = GPathHighlightInteraction(
        selection: selection,
        algorithm: algorithm,
        direction: GTraversalDirection.both,
        useEdgeWeights: true,
      );
      addTearDown(both.dispose);
      expect(() => both.findPath(start, end), throwsStateError);
      graph.addEdge(id: 'ba', fromVid: 'b', toVid: sourceId, weight: -3);
      expect(() => path.showPath(start, end), throwsStateError);
      expect(path.path, same(result));
      expect(selection.selectedNodes, result.nodes.toSet());
      expect(graph.hasVertex(sourceId), true);
      expect(graph.vertexCount, 4);
      expect(graph.edgeCount, 4);
      expect(graph.edgeIterator.map((edge) => edge.weight), [-3, 4, 5, -3]);
    });
  }

  test('A* 启发函数使用原始节点，其他算法不调用启发函数', () {
    final graph = _graph();
    final selection = GSelectionModel(graph);
    final visited = <String>{};
    const estimates = {'a': 4.0, 'b': 2.0, 'c': 0.0, 'd': 5.0, 'e': 0.0};
    final aStar = GPathHighlightInteraction(
      selection: selection,
      algorithm: GraphPathAlg.aStar,
      useEdgeWeights: true,
      heuristic: (current, goal) {
        expect(current, same(graph.vertexOf(current.id)));
        expect(goal, same(graph.vertexOf('c')));
        visited.add(current.id);
        return estimates[current.id]!;
      },
    );
    final dijkstra = GPathHighlightInteraction(
      selection: selection,
      useEdgeWeights: true,
      heuristic: (_, _) => throw StateError('不应调用启发函数'),
    );
    final invalid = GPathHighlightInteraction(
      selection: selection,
      algorithm: GraphPathAlg.aStar,
      heuristic: (_, _) => double.nan,
    );
    addTearDown(selection.dispose);
    addTearDown(aStar.dispose);
    addTearDown(dijkstra.dispose);
    addTearDown(invalid.dispose);
    final result = aStar.showPath(graph.vertexOf('a'), graph.vertexOf('c'))!;
    expect(result.cost, 4);
    expect(result.edges.map((edge) => edge.id), ['ab', 'bc']);
    expect(visited, containsAll(['a', 'c']));
    expect(dijkstra.algorithm, GraphPathAlg.dijkstra);
    expect(dijkstra.findPath(graph.vertexOf('a'), graph.vertexOf('c'))!.cost, 4);
    expect(() => invalid.showPath(graph.vertexOf('a'), graph.vertexOf('c')), throwsArgumentError);
    expect(selection.selectedNodes, result.nodes.toSet());
  });

  test('路径自定义权重和非法边权不会破坏已有选择', () {
    final graph = _graph();
    final selection = GSelectionModel(graph);
    addTearDown(selection.dispose);
    final path = GPathHighlightInteraction(
      selection: selection,
      edgeWeight: (edge) => edge.id == 'ac' ? 0.25 : 100,
    );
    addTearDown(path.dispose);
    expect(path.showPath(graph.vertexOf('a'), graph.vertexOf('c'))!.cost, 0.25);
    final selected = selection.selectedNodes;
    for (final cost in [-1.0, double.nan, double.infinity]) {
      final invalid = GPathHighlightInteraction(selection: selection, edgeWeight: (_) => cost);
      expect(() => invalid.showPath(graph.vertexOf('a'), graph.vertexOf('c')), throwsArgumentError);
      expect(selection.selectedNodes, selected);
      invalid.dispose();
    }
    expect(() => path.findPath(Vertex(id: 'missing'), graph.vertexOf('a')), throwsArgumentError);
  });

  testWidgets('真实悬停和点击触发邻居高亮，离开和再次点击会清理状态', (tester) async {
    final graph = _graph();
    final selection = GSelectionModel(graph);
    final hover = GNeighborsHighlightInteraction(
      selection: selection,
      direction: GTraversalDirection.outgoing,
    );
    final scene = await _show(tester, graph, [hover]);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(scene.screen('a'));
    await tester.pump();
    expect(_nodes(selection), {'a', 'b', 'c'});
    expect(scene.node('a').containsState(NodeState.active), true);
    expect(scene.node('d').containsState(NodeState.inactive), true);
    expect(scene.edge('ab').containsState(NodeState.active), true);
    expect(scene.edge('cd').containsState(NodeState.inactive), true);
    await mouse.moveTo(scene.background);
    await tester.pump();
    expect(selection.isEmpty, true);
    expect(scene.node('d').status, isEmpty);
    await mouse.removePointer();
    await scene.close(tester);
    selection.dispose();

    final clickSelection = GSelectionModel(graph);
    final click = GNeighborsHighlightInteraction(
      selection: clickSelection,
      events: const [TriggerEvent.tap],
    );
    final clickScene = await _show(tester, graph, [click]);
    await tester.tapAt(clickScene.screen('a'));
    await tester.pump();
    expect(clickSelection.isNotEmpty, true);
    await tester.tapAt(clickScene.screen('a'));
    await tester.pump();
    expect(clickSelection.isEmpty, true);
    await clickScene.close(tester);
    clickSelection.dispose();
  });

  testWidgets('高亮跟随布局重建且多个交互清理时保留彼此和已有状态', (tester) async {
    final graph = _graph();
    final firstSelection = GSelectionModel(graph);
    final secondSelection = GSelectionModel(graph);
    final first = GNeighborsHighlightInteraction(selection: firstSelection, hops: 0);
    final second = GNeighborsHighlightInteraction(selection: secondSelection, hops: 0);
    final scene = await _show(tester, graph, [first, second]);
    scene.node('e').addState(NodeState.selected);
    scene.node('e').addState(NodeState.inactive);
    first.highlightNode(graph.vertexOf('a'));
    second.highlightNode(graph.vertexOf('a'));
    first.clear();
    expect(scene.node('a').containsState(NodeState.active), true);
    expect(scene.node('e').containsState(NodeState.selected), true);
    final oldEdge = scene.edge('ab');
    scene.view.requestLayout(LayoutReason.other);
    await tester.pumpAndSettle();
    expect(scene.edge('ab'), isNot(same(oldEdge)));
    expect(scene.edge('ab').containsState(NodeState.inactive), true);
    expect(scene.node('a').containsState(NodeState.active), true);
    second.dispose();
    expect(scene.node('a').containsState(NodeState.active), false);
    expect(scene.node('e').containsState(NodeState.selected), true);
    expect(scene.node('e').containsState(NodeState.inactive), true);
    await scene.close(tester);
    firstSelection.dispose();
    secondSelection.dispose();
  });

  testWidgets('两次真实点击选择路径，第三次重置起点，背景清除', (tester) async {
    final graph = _graph();
    final selection = GSelectionModel(graph);
    final path = GPathHighlightInteraction(selection: selection, useEdgeWeights: true);
    final scene = await _show(tester, graph, [path]);
    await tester.tapAt(scene.screen('a'));
    await tester.tapAt(scene.screen('c'));
    await tester.pump();
    expect(path.path!.cost, 4);
    expect(scene.edge('ab').containsState(NodeState.active), true);
    expect(scene.edge('ac').containsState(NodeState.inactive), true);
    graph.removeEdge('ab');
    scene.view.requestLayout(LayoutReason.other);
    await tester.pumpAndSettle();
    expect(path.path!.cost, 10);
    expect(scene.edge('ac').containsState(NodeState.active), true);
    await tester.tapAt(scene.screen('b'));
    await tester.pump();
    expect(path.start!.id, 'b');
    expect(path.end, isNull);
    expect(path.path, isNull);
    await tester.tapAt(scene.background);
    await tester.pump();
    expect(selection.isEmpty, true);
    expect(path.start, isNull);
    await scene.close(tester);
    selection.dispose();
  });

  testWidgets('固定交互支持纯点击模式及释放全部固定节点', (tester) async {
    final graph = _twoNodes();
    final pins = GNodePinInteraction<int, int>(enableDrag: false);
    final scene = await _show(tester, graph, [pins], layout: _force());
    await tester.tapAt(scene.screen('a'));
    await tester.pumpAndSettle();
    expect(pins.isPinned(graph.vertexOf('a')), true);
    final a = scene.runtime[graph.vertexOf('a')] as GForceVertexAttr;
    expect(a.fx, a.x);
    await tester.tapAt(scene.screen('a'));
    await tester.pumpAndSettle();
    expect(pins.isPinned(graph.vertexOf('a')), false);
    expect(pins.pinNode(graph.vertexOf('a')), true);
    final b = scene.runtime[graph.vertexOf('b')] as GForceVertexAttr;
    b.fx = b.x;
    expect(pins.releaseAll(), 2);
    expect(a.fx, isNull);
    expect(b.fx, isNull);
    expect(scene.runtime.pinnedPositions, isEmpty);
    expect(pins.releaseAll(), 0);
    await tester.pumpAndSettle();
    await scene.close(tester);
  });

  testWidgets('拖动后保持固定并跨布局重建，取消拖动不会新增固定', (tester) async {
    final graph = _twoNodes();
    final pins = GNodePinInteraction<int, int>(pinOnDragEnd: true, toggleOnTap: false);
    final scene = await _show(tester, graph, [pins], layout: _force());
    var pointer = await tester.startGesture(scene.screen('a'));
    await pointer.moveBy(const Offset(70, 35));
    await tester.pump();
    final expected = scene.position('a');
    await pointer.up();
    await tester.pumpAndSettle();
    expect(pins.isPinned(graph.vertexOf('a')), true);
    expect(scene.position('a'), expected);
    scene.view.requestLayout(LayoutReason.other);
    await tester.pumpAndSettle();
    expect(scene.position('a'), expected);
    pointer = await tester.startGesture(scene.screen('a'));
    await pointer.moveBy(const Offset(-20, 15));
    await tester.pump();
    await pointer.up();
    await tester.pumpAndSettle();
    expect(scene.position('a'), expected + const Offset(-20, 15));
    expect(pins.unpinNode(graph.vertexOf('a')), true);
    await tester.pumpAndSettle();
    pointer = await tester.startGesture(scene.screen('a'));
    await pointer.moveBy(const Offset(20, 30));
    await tester.pump();
    await pointer.cancel();
    await tester.pumpAndSettle();
    expect(pins.isPinned(graph.vertexOf('a')), false);
    await scene.close(tester);
  });

  for (final (name, layout) in <(String, GraphLayout<int, int, LayoutAttr, LayoutAttr>)>[
    ('静态布局', _FixtureLayout()),
    ('ForceAtlas2', ForceAtlas2Layout<int, int>(maxIterations: 1, fpsRatio: 0)),
    ('力导向布局', GraphForceDirectedLayout<int, int>(maxIterations: 1, fpsRatio: 0)),
  ]) {
    testWidgets('$name 的固定位置在重新布局后保持', (tester) async {
      final graph = _twoNodes();
      final pins = GNodePinInteraction<int, int>(toggleOnTap: false);
      final scene = await _show(tester, graph, [pins], layout: layout);
      expect(pins.pinNode(graph.vertexOf('a')), true);
      final expected = scene.position('a');
      scene.view.requestLayout(LayoutReason.other);
      await tester.pumpAndSettle();
      expect(scene.position('a'), expected);
      expect(pins.releaseAll(), 1);
      expect(pins.isPinned(graph.vertexOf('a')), false);
      await scene.close(tester);
    });
  }

  testWidgets('聚焦节点、选中子图及全图，保持居中并适配缩放和平移', (tester) async {
    final graph = _graph();
    final selection = GSelectionModel(graph);
    final focus = GFocusInteraction(selection: selection, padding: 20);
    final scene = await _show(tester, graph, [focus]);
    final camera = scene.view.coord.worldCamera!;
    camera.scrollTo(const Offset(100, 50));
    camera.zoomAtView(2, Offset.zero);
    expect(focus.focusNode(graph.vertexOf('a')), true);
    final center = Offset(camera.x.viewSize / 2, camera.y.viewSize / 2);
    expect(camera.contentToView(scene.position('a')), center);
    selection.replace(nodes: [graph.vertexOf('a'), graph.vertexOf('c')]);
    expect(focus.focusSelection(), true);
    _expectVisible(scene, ['a', 'c'], 20);
    expect(_nodes(selection), {'a', 'c'});
    expect(focus.fitAll(), true);
    _expectVisible(scene, ['a', 'b', 'c', 'd', 'e'], 20);
    final fittedScale = camera.scale;
    expect(focus.focusSelection(), true);
    expect(camera.x.zoom, greaterThan(fittedScale.dx));
    selection.replace(edges: [graph.edgeOf('ab')]);
    expect(focus.focusSelection(), true);
    final edge = scene.edge('ab').shape as LineShape;
    expect(camera.contentToView((edge.start + edge.end) / 2), center);
    focus.onDoubleTap(
      scene.view.context,
      GestureEvent(
        type: GestureType.doubleTap,
        rawEvent: PointerUpEvent(position: scene.localBackground),
      ),
    );
    expect(camera.scale, fittedScale);
    selection.clear();
    expect(focus.focusSelection(), false);
    focus.enable = false;
    expect(focus.focusNode(graph.vertexOf('a')), false);
    await scene.close(tester);
    selection.dispose();
  });

  testWidgets('选择变化可自动聚焦，卸载后解除监听', (tester) async {
    final graph = _graph();
    final selection = GSelectionModel(graph);
    final focus = GFocusInteraction(selection: selection, focusOnSelectionChange: true);
    final scene = await _show(tester, graph, [focus]);
    selection.replace(nodes: [graph.vertexOf('b')]);
    final camera = scene.view.coord.worldCamera!;
    expect(camera.contentToView(scene.position('b')), Offset(camera.x.viewSize / 2, camera.y.viewSize / 2));
    await scene.close(tester);
    selection.replace(nodes: [graph.vertexOf('c')]);
    selection.dispose();
  });

  testWidgets('力导向布局的预设固定可以解除且重新布局不会恢复', (tester) async {
    final graph = _twoNodes();
    final pins = GNodePinInteraction<int, int>(enableDrag: false);
    final scene = await _show(
      tester,
      graph,
      [pins],
      layout: GraphForceDirectedLayout<int, int>(
        maxIterations: 1,
        fpsRatio: 0,
        fixedPosFun: (node) => node.id == 'a' ? const Offset(90, 90) : null,
      ),
    );
    expect(pins.isPinned(graph.vertexOf('a')), true);
    expect(pins.releaseAll(), 1);
    await tester.pumpAndSettle();
    expect(pins.isPinned(graph.vertexOf('a')), false);
    scene.view.requestLayout(LayoutReason.other);
    await tester.pumpAndSettle();
    expect(pins.isPinned(graph.vertexOf('a')), false);
    expect(pins.pinNode(graph.vertexOf('a')), true);
    await tester.pumpAndSettle();
    expect(pins.isPinned(graph.vertexOf('a')), true);
    await scene.close(tester);
  });

  testWidgets('拖拽固定、邻居、路径和聚焦可同时分发点击事件', (tester) async {
    final graph = _graph();
    final neighborsSelection = GSelectionModel(graph);
    final pathSelection = GSelectionModel(graph);
    final pins = GNodePinInteraction<int, int>();
    final neighbors = GNeighborsHighlightInteraction(selection: neighborsSelection);
    final path = GPathHighlightInteraction(selection: pathSelection);
    final focus = GFocusInteraction(selection: pathSelection, events: const [TriggerEvent.doubleTap]);
    final scene = await _show(tester, graph, [pins, neighbors, path, focus]);
    await tester.tapAt(scene.screen('a'));
    await tester.pump();
    expect(pins.isPinned(graph.vertexOf('a')), true);
    expect(path.start!.id, 'a');
    await tester.tapAt(scene.screen('c'));
    await tester.pump();
    expect(path.path, isNotNull);
    expect(pins.isPinned(graph.vertexOf('c')), true);
    expect(pins.releaseAll(), 2);
    await scene.close(tester);
    neighborsSelection.dispose();
    pathSelection.dispose();
  });
}

Set<String> _nodes(GSelectionModel<int, int> selection) =>
    selection.selectedNodes.map((node) => node.id).toSet();
Set<String> _edges(GSelectionModel<int, int> selection) =>
    selection.selectedEdges.map((edge) => edge.id).toSet();

Graph<int, int> _graph() {
  final graph = Graph<int, int>(
    directed: true,
    vertices: [
      for (final id in ['a', 'b', 'c', 'd', 'e']) Vertex(id: id),
    ],
  );
  for (final (id, from, to, weight) in [
    ('ab', 'a', 'b', 2.0),
    ('bc', 'b', 'c', 2.0),
    ('ac', 'a', 'c', 10.0),
    ('cd', 'c', 'd', 1.0),
    ('da', 'd', 'a', 1.0),
  ]) {
    graph.addEdge(id: id, fromVid: from, toVid: to, weight: weight);
  }
  return graph;
}

Graph<int, int> _twoNodes() => Graph<int, int>(
  vertices: [
    Vertex(id: 'a'),
    Vertex(id: 'b'),
  ],
)..addEdge(id: 'ab', fromVid: 'a', toVid: 'b');

GraphForceLayout<int, int> _force() => GraphForceLayout<int, int>(
  [LinkForce<int, int>()],
  maxIterations: 1,
  fpsRatio: 0,
  alphaDecay: 0.2,
  nodeSizeFun: (_) => const Size.square(10),
);

Future<_Scene> _show(
  WidgetTester tester,
  Graph<int, int> graph,
  List<Interaction> interactions, {
  GraphLayout<int, int, LayoutAttr, LayoutAttr>? layout,
}) async {
  final mark = GraphMark<int, int>(
    id: 'network',
    layout: layout ?? _FixtureLayout(),
    dataProvider: ConstGraphDataProvider(graph),
  );
  final option = ChartOption(marks: [mark], coord: [CustomCoord()], interactions: interactions);
  await tester.pumpWidget(
    fw.Directionality(
      textDirection: fw.TextDirection.ltr,
      child: fw.Center(child: fw.SizedBox(width: 400, height: 300, child: Chart(option))),
    ),
  );
  await tester.pumpAndSettle();
  return _Scene(
    option,
    mark,
    option.context!.viewManager.markViewMap[mark]! as GraphView<int, int>,
    tester.renderObject<fw.RenderBox>(find.byType(Chart)),
  );
}

class _FixtureLayout extends RectStaticGraphLayout<int, int> {
  @override
  LineLayoutAttr buildEdgeAttr(Edge<int> edge) => LinkedLineAttr(edge);

  @override
  void onLayout(CoreMarkView view, GRectRuntime<int, int> runtime, LayoutCallback refresher) {
    const positions = {
      'a': Offset(60, 60),
      'b': Offset(200, 60),
      'c': Offset(200, 180),
      'd': Offset(60, 180),
      'e': Offset(600, 420),
    };
    for (final node in runtime.vertexList) {
      runtime[node]
        ..x = positions[node.id]!.dx
        ..y = positions[node.id]!.dy;
    }
  }
}

class _Scene {
  final ChartOption option;
  final GraphMark<int, int> mark;
  final GraphView<int, int> view;
  final fw.RenderBox box;

  _Scene(this.option, this.mark, this.view, this.box);

  GraphLayoutRuntime<int, int, LayoutAttr, LayoutAttr> get runtime => view.renderData!;
  LeafElement node(String id) => runtime.element(runtime.data.vertexOf(id))!;
  MarkElement edge(String id) => runtime.edgeMap[runtime.data.edgeOf(id)]!;
  Offset position(String id) => view.graphLayout.nodeDragPosition(runtime, runtime.data.vertexOf(id))!;
  Offset screen(String id) => box.localToGlobal(view.localToGlobal(position(id), includeScroll: true));
  Offset get localBackground => view.globalOffset + const Offset(8, 8);
  Offset get background => box.localToGlobal(localBackground);

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const fw.SizedBox.shrink());
    await tester.pump();
    for (final interaction in option.interactions) {
      interaction.dispose();
    }
    mark.dataProvider.dispose();
    mark.transformLayout.dispose();
    expect(tester.takeException(), isNull);
    expect(tester.binding.transientCallbackCount, 0);
  }
}

void _expectVisible(_Scene scene, Iterable<String> nodes, double padding) {
  final camera = scene.view.coord.worldCamera!;
  for (final id in nodes) {
    final rect = scene.node(id).boundary.asRect;
    final topLeft = camera.contentToView(rect.topLeft);
    final bottomRight = camera.contentToView(rect.bottomRight);
    expect(topLeft.dx, greaterThanOrEqualTo(padding - 1e-6));
    expect(topLeft.dy, greaterThanOrEqualTo(padding - 1e-6));
    expect(bottomRight.dx, lessThanOrEqualTo(camera.x.viewSize - padding + 1e-6));
    expect(bottomRight.dy, lessThanOrEqualTo(camera.y.viewSize - padding + 1e-6));
  }
}
