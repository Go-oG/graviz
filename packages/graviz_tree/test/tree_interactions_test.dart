import 'dart:async';
import 'dart:ui' show Rect;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import 'support/tree_scene.dart';

void main() {
  testWidgets('真实鼠标悬停与点击通过手势分发触发层级交互', (tester) async {
    final tree = sampleTree();
    final selection = TreeSelectionModel(tree, nodeIdGetter: nodeId);
    addTearDown(selection.dispose);
    final hover = TreeRelationHighlightInteraction<String>();
    final select = TreeSelectInteraction(selection: selection);
    final scene = await showTree(tester, tree: tree, interactions: [hover, select]);
    final box = tester.renderObject<fw.RenderBox>(find.byType(Chart));
    final position = box.localToGlobal(scene.position('a'));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(position);
    await tester.pump();
    expect(_stateNodes(scene, NodeState.active), {'root', 'branch', 'a'});
    await tester.tapAt(position);
    await tester.pumpAndSettle();
    expect(selection.selectedIds, {'a'});
    await mouse.moveTo(Offset.zero);
    await tester.pump();
    expect(_stateNodes(scene, NodeState.active), isEmpty);
    expect(_stateNodes(scene, NodeState.selected), {'a'});
    await mouse.removePointer();
    await scene.close(tester);
  });

  testWidgets('替换树数据后恢复同标识的选择和下钻，删除分支后清理状态', (tester) async {
    final tree = sampleTree();
    final selection = TreeSelectionModel(tree, nodeIdGetter: nodeId);
    addTearDown(selection.dispose);
    selection.add(nodes: [tree.getNode('branch')!], scope: TreeSelectionScope.subtree);
    final select = TreeSelectInteraction(selection: selection, markId: 'tree');
    final scene = await showTree(tester, tree: tree, interactions: [select]);
    final controller = scene.view.mark.drillController;
    controller.drillTo(tree.getNode('branch')!);
    await tester.pumpAndSettle();
    final replacement = sampleTree()
      ..remove('b')
      ..add('branch', 'c');
    final provider = scene.view.mark.dataProvider as TreeDataProvider<String>;
    provider.tree = replacement;
    provider.setData(treeNodes(replacement));
    await tester.pumpAndSettle();
    expect(controller.currentRoot, same(replacement.getNode('branch')));
    expect(selection.tree, same(replacement));
    expect(selection.selectedIds, {'branch', 'a', 'c'});
    expect(selection.selectedRoots.single, same(replacement.getNode('branch')));
    expect(_stateNodes(scene, NodeState.selected), {'branch', 'a', 'c'});
    replacement.remove('branch');
    provider.setData(treeNodes(replacement));
    await tester.pumpAndSettle();
    expect(controller.hasDrilled, false);
    expect(controller.breadcrumb, [replacement.root]);
    expect(selection.isEmpty, true);
    await scene.close(tester);
  });

  testWidgets('关系高亮与分支选择独立，布局重建后重新应用状态', (tester) async {
    final tree = sampleTree();
    final selection = TreeSelectionModel(tree, nodeIdGetter: nodeId);
    addTearDown(selection.dispose);
    final hover = TreeRelationHighlightInteraction<String>();
    final select = TreeSelectInteraction(
      selection: selection,
      scope: TreeSelectionScope.subtree,
      hitStrategy: TreeHitStrategy.directChild,
    );
    final scene = await showTree(tester, tree: tree, interactions: [hover, select]);
    hover.onHoverStart(scene.context, scene.event('a'));
    expect(_stateNodes(scene, NodeState.active), {'root', 'branch', 'a'});
    expect(_stateNodes(scene, NodeState.inactive), {'b', 'other'});
    select.onTap(scene.context, scene.event('a'));
    expect(selection.selectedRoots.map(nodeId), ['branch']);
    expect(_stateNodes(scene, NodeState.selected), {'branch', 'a', 'b'});
    hover.onHoverEnd(scene.context, scene.event('a'));
    expect(_stateNodes(scene, NodeState.active), isEmpty);
    expect(_stateNodes(scene, NodeState.selected), {'branch', 'a', 'b'});
    scene.view.requestLayout(LayoutReason.other);
    await tester.pumpAndSettle();
    expect(_stateNodes(scene, NodeState.selected), {'branch', 'a', 'b'});
    select.onTap(scene.context, scene.event('a'));
    expect(selection.isEmpty, true);
    expect(_stateNodes(scene, NodeState.selected), isEmpty);
    await scene.close(tester);
  });

  testWidgets('多种关系高亮共享状态，清理时保留其他交互及已有状态', (tester) async {
    final ancestors = TreeRelationHighlightInteraction<String>();
    final subtree = TreeRelationHighlightInteraction<String>(scope: TreeRelationScope.descendants);
    final scene = await showTree(tester, interactions: [ancestors, subtree]);
    scene.element('other').addState(NodeState.active);
    ancestors.highlightNode(scene.view, scene.node('a'));
    subtree.highlightNode(scene.view, scene.node('branch'));
    ancestors.clear();
    expect(_stateNodes(scene, NodeState.active), {'branch', 'a', 'b', 'other'});
    subtree.clear();
    expect(_stateNodes(scene, NodeState.active), {'other'});
    expect(_stateNodes(scene, NodeState.inactive), isEmpty);
    await scene.close(tester);
  });

  testWidgets('两节点路径同时高亮唯一路径上的节点与边', (tester) async {
    final path = TreePathHighlightInteraction<String>();
    final scene = await showTree(tester, layout: TidyTreeLayout<String>.uniform(fitMode: TreeFitMode.none), interactions: [path]);
    path.onTap(scene.context, scene.event('a'));
    path.onTap(scene.context, scene.event('other'));
    expect(path.path.map(nodeId), ['a', 'branch', 'root', 'other']);
    expect(_stateNodes(scene, NodeState.active), {'a', 'branch', 'root', 'other'});
    final activeEdges = scene.view.renderData!.unmodifiedEdges.where((edge) => edge.containsState(NodeState.active));
    expect(activeEdges.map((edge) => '${edge.from.data}:${edge.to.data}').toSet(), {
      'branch:a',
      'root:branch',
      'root:other',
    });
    final snapshot = path.path;
    expect(() => snapshot.clear(), throwsUnsupportedError);
    scene.view.requestLayout(LayoutReason.other);
    await tester.pumpAndSettle();
    expect(_stateNodes(scene, NodeState.active), {'a', 'branch', 'root', 'other'});
    path.clear();
    expect(_stateNodes(scene, NodeState.active), isEmpty);
    await scene.close(tester);
  });

  testWidgets('连续异步下钻只提交最新请求，返回操作取消待处理请求', (tester) async {
    final tree = sampleTree()..add('other', 'c');
    final pending = <String, Completer<bool>>{};
    final applied = <String>[];
    final drill = DrillDownInteraction<String>(
      onBeforeDrillDown: (_, _, _, node) => (pending[node.data] = Completer<bool>()).future,
      onAfterDrillDown: (_, _, _, node) => applied.add(node.data),
    );
    final scene = await showTree(tester, tree: tree, interactions: [drill], onlyDrawLeaf: true);
    drill.onTap(scene.context, scene.event('a'));
    drill.onTap(scene.context, scene.event('c'));
    pending['other']!.complete(true);
    await tester.pumpAndSettle();
    pending['branch']!.complete(true);
    await tester.pumpAndSettle();
    expect(drill.currentRoot!.data, 'other');
    expect(applied, ['other']);
    expect(drill.breadcrumb.map(nodeId), ['root', 'other']);
    await drill.reset(scene.context);
    await tester.pumpAndSettle();
    drill.onTap(scene.context, scene.event('a'));
    await drill.reset(scene.context);
    pending['branch']!.complete(true);
    await tester.pumpAndSettle();
    expect(drill.hasDrilled, false);
    expect(applied, ['other']);
    await scene.close(tester);
  });

  testWidgets('切换下钻目标视图时先验证命中，再清空目标历史并提交', (tester) async {
    final drill = DrillDownInteraction<String>();
    final scene = await showTree(tester, overlay: true, interactions: [drill]);
    drill.onTap(scene.context, scene.event('a'));
    await tester.pumpAndSettle();
    expect(scene.views.first.mark.drillController.hasDrilled, false);
    expect(scene.views.last.mark.drillController.currentRoot, same(scene.node('branch')));
    expect(drill.currentRoot, same(scene.node('branch')));
    expect(drill.drillStack, hasLength(2));
    await scene.close(tester);
  });

  testWidgets('异步下钻在视图销毁后不提交，也不调用完成回调', (tester) async {
    final pending = Completer<bool>();
    var applied = false;
    final drill = DrillDownInteraction<String>(
      onBeforeDrillDown: (_, _, _, _) => pending.future,
      onAfterDrillDown: (_, _, _, _) {
        applied = true;
      },
    );
    final scene = await showTree(tester, interactions: [drill]);
    drill.onTap(scene.context, scene.event('a'));
    await scene.close(tester);
    pending.complete(true);
    await tester.pump();
    expect(applied, false);
  });

  testWidgets('显示深度将中间分支作为末端，下钻后深度相对新根计算', (tester) async {
    final drill = DrillDownInteraction<String>();
    final scene = await showTree(tester, interactions: [drill], onlyDrawLeaf: true, maxVisibleDepth: 1);
    expect(
      scene.view
          .getAllElements()
          .whereType<LeafElement>()
          .map((element) => element.datum.origin)
          .cast<TreeNode<String>>()
          .map(nodeId)
          .toSet(),
      {'branch', 'other'},
    );
    final hit = const TreeHitTester<String>().hitTest(scene.views, scene.position('a'))! as TreeNodeHitResult<String>;
    expect(hit.node.data, 'branch');
    drill.onTap(scene.context, scene.event('a'));
    await tester.pumpAndSettle();
    expect(drill.currentRoot!.data, 'branch');
    expect(
      scene.view
          .getAllElements()
          .whereType<LeafElement>()
          .map((element) => element.datum.origin)
          .cast<TreeNode<String>>()
          .map(nodeId)
          .toSet(),
      {'a', 'b'},
    );
    expect(scene.view.isRenderNode(scene.node('other')), false);
    await drill.drillUp(scene.context);
    await tester.pumpAndSettle();
    expect(drill.hasDrilled, false);
    await scene.close(tester);
  });

  for (final (name, layout) in <(String, HierarchicalLayout<String, LayoutAttr, LayoutAttr> Function())>[
    ('Tidy Uniform', () => TidyTreeLayout<String>.uniform(padding: 12)),
    ('Tidy Layered', () => TidyTreeLayout<String>.layered()),
    ('Tidy NonLayered', () => TidyTreeLayout<String>.nonLayered()),
    ('MindMap', () => TreeMindMapLayout<String>()),
    ('Indented', () => TreeIndentedLayout<String>()),
    ('Fishbone', () => TreeFishboneLayout<String>()),
    ('Radial', () => TreeRadialLayout<String>()),
    ('Radial Tidy', () => TreeRadialLayout<String>(useTidy: true)),
    ('Cluster', () => ClusterLayout<String>(padding: 12)),
    ('Cluster Depth', () => ClusterLayout<String>(alignLeaves: false, padding: 12)),
  ]) {
    testWidgets('$name 折叠后隐藏后代和连线，展开恢复且原始树保持完整', (tester) async {
      final expansion = TreeExpansionController<String>(nodeIdGetter: nodeId, initialDepth: 1);
      addTearDown(expansion.dispose);
      final collapse = TreeExpandCollapseInteraction<String>();
      final scene = await showTree(tester, layout: layout(), expansion: expansion, interactions: [collapse]);
      expect(_visibleIds(scene), {'root', 'branch', 'other'});
      expect(scene.view.renderData!.edgeElementList, hasLength(2));
      final oldHit = const TreeHitTester<String>().hitTest(scene.views, scene.position('branch'))!;
      expect(collapse.toggleNode(scene.node('branch')), true);
      expect(oldHit.isCurrent, false);
      await tester.pumpAndSettle();
      expect(_visibleIds(scene), {'root', 'branch', 'a', 'b', 'other'});
      expect(scene.view.renderData!.edgeElementList, hasLength(4));
      final oldEdges = scene.view.renderData!.unmodifiedEdges.toList();
      collapse.toggleNode(scene.node('root'));
      await tester.pumpAndSettle();
      expect(_visibleIds(scene), {'root'});
      expect(scene.view.renderData!.edgeElementList, isEmpty);
      expect(oldEdges.every((edge) => edge.attr == null), true);
      expect(scene.view.isRenderNode(scene.node('a')), false);
      expect(scene.tree.childrenCount, 5);
      expansion.reveal(scene.node('a'));
      await tester.pumpAndSettle();
      expect(_visibleIds(scene), {'root', 'branch', 'a', 'b', 'other'});
      await scene.close(tester);
    });
  }

  testWidgets('聚焦节点与分支只改变相机，保留下钻和选择状态', (tester) async {
    final tree = sampleTree();
    final selection = TreeSelectionModel(tree, nodeIdGetter: nodeId);
    addTearDown(selection.dispose);
    selection.add(nodes: [tree.getNode('a')!]);
    final focus = TreeFocusInteraction<String>(selection: selection);
    final scene = await showTree(tester, tree: tree, interactions: [focus]);
    final runtime = scene.view.renderData;
    expect(focus.focusNode(scene.node('a')), true);
    await tester.pumpAndSettle();
    final center = scene.position('a') - scene.view.globalOffset;
    expect(center.dx, closeTo(scene.view.width / 2, 1e-6));
    expect(center.dy, closeTo(scene.view.height / 2, 1e-6));
    expect(scene.view.mark.drillController.hasDrilled, false);
    expect(scene.view.renderData, same(runtime));
    expect(selection.selectedIds, {'a'});
    expect(focus.fitAll(), true);
    expect(focus.focusSubtree(scene.node('branch')), true);
    await scene.close(tester);
  });

  testWidgets('框选使用统一命中筛选，隐藏父区域不会扩大选择', (tester) async {
    final tree = sampleTree();
    final selection = TreeSelectionModel(tree, nodeIdGetter: nodeId);
    addTearDown(selection.dispose);
    final brush = TreeBrushSelectInteraction(
      selection: selection,
      brush: const Brush(strategy: BrushHitStrategy.center),
    );
    final scene = await showTree(tester, tree: tree, interactions: [brush]);
    final rect = InteractionUtil.localRectToGlobal(scene.view, scene.element('a').boundary.asRect.deflate(1));
    brush.selectRect(scene.context, scene.view.coord, rect);
    expect(selection.selectedIds, {'a'});
    expect(_stateNodes(scene, NodeState.selected), {'a'});
    brush.moveToSelection(scene.context, scene.view.coord.coord, rect, notifyEvent: false);
    expect(selection.selectedIds, {'a'});
    brush.removeBrush(c: scene.context);
    expect(selection.isEmpty, true);
    await scene.close(tester);
  });

  testWidgets('禁用交互不响应输入，选区事件通过完整框选流程提交', (tester) async {
    final tree = sampleTree();
    final selection = TreeSelectionModel(tree, nodeIdGetter: nodeId);
    addTearDown(selection.dispose);
    final select = TreeSelectInteraction(selection: selection, enable: false);
    final brush = _InspectableBrush(selection: selection);
    final scene = await showTree(tester, tree: tree, interactions: [select, brush]);
    select.onTap(scene.context, scene.event('a'));
    expect(selection.isEmpty, true);
    final rect = InteractionUtil.localRectToGlobal(scene.view, scene.element('a').boundary.asRect.deflate(2));
    expect(brush.hitTest(scene.context, rect.topLeft), true);
    GestureEvent eventAt(Offset position) => GestureEvent(
      type: GestureType.scrollMove,
      rawEvent: PointerMoveEvent(position: position),
    );
    brush.onScrollStart(scene.context, eventAt(rect.topLeft));
    expect(brush.selectionRect, isNotNull);
    brush.onScrollUpdate(scene.context, eventAt(rect.bottomRight));
    expect(brush.selectionRect!.size, rect.size);
    expect(selection.isEmpty, true);
    brush.onScrollEnd(scene.context, eventAt(rect.bottomRight));
    expect(brush.endedRect, rect);
    expect(brush.endedCoord, same(scene.view.coord));
    expect(selection.selectedIds, {'a'});
    await scene.close(tester);
  });

  test('面包屑反映真实祖先，跳回被跨过的祖先时截断历史', () {
    final tree = sampleTree();
    final controller = TreeDrillController(initialRoot: tree.root);
    addTearDown(controller.dispose);
    controller.drillTo(tree.getNode('a')!);
    expect(controller.drillStack, hasLength(2));
    expect(controller.breadcrumb.map(nodeId), ['root', 'branch', 'a']);
    expect(controller.drillToAncestor(tree.getNode('branch')!), true);
    expect(controller.drillStack.map((node) => node?.data), ['root', 'branch']);
    expect(controller.drillToAncestor(tree.root!), true);
    expect(controller.canDrillUp, false);
  });
}

Set<String> _stateNodes(TreeScene scene, NodeState state) => scene.view.renderData!.vertexNodeMap.entries
    .where((entry) => entry.value.containsState(state))
    .map((entry) => entry.key.data)
    .toSet();

Set<String> _visibleIds(TreeScene scene) =>
    scene.view.renderData!.vertexElementList.map((element) => (element.datum.origin as TreeNode<String>).data).toSet();

class _InspectableBrush extends TreeBrushSelectInteraction<String> {
  _InspectableBrush({required super.selection}) : super(brush: const Brush(strategy: BrushHitStrategy.center));

  Rect? get selectionRect => controller?.rect;
  Rect? endedRect;
  CoordView? endedCoord;

  @override
  void didEndBrush(Context c, CoordView coord, Rect rect) {
    endedRect = rect;
    endedCoord = coord;
    super.didEndBrush(c, coord, rect);
  }
}
