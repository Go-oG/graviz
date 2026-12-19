import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import 'support/tree_scene.dart';

void main() {
  test('分支入口与实际选择分别保存，快照不可变且重复操作不通知', () {
    final tree = sampleTree();
    final model = TreeSelectionModel(tree, nodeIdGetter: nodeId);
    addTearDown(model.dispose);
    var changes = 0;
    model.addListener(() => changes++);
    final branch = tree.getNode('branch')!;
    model.replace(nodes: [branch], scope: TreeSelectionScope.subtree);
    expect(model.selectedRoots, {branch});
    expect(model.selectedIds, {'branch', 'a', 'b'});
    expect(model.replace(nodes: [branch], scope: TreeSelectionScope.subtree), false);
    final snapshot = model.selectedNodes;
    expect(() => snapshot.clear(), throwsUnsupportedError);
    model.toggle(nodes: [branch, branch], scope: TreeSelectionScope.subtree);
    expect(model.isEmpty, true);
    expect(snapshot.map(nodeId), {'branch', 'a', 'b'});
    expect(changes, 2);
  });

  test('叶子选择随数据变化同步，替换树时保留稳定标识', () {
    final tree = sampleTree();
    final model = TreeSelectionModel(tree, nodeIdGetter: nodeId);
    addTearDown(model.dispose);
    model.replace(nodes: [tree.getNode('branch')!], scope: TreeSelectionScope.leaves);
    expect(model.selectedIds, {'a', 'b'});
    tree.add('branch', 'c');
    expect(model.synchronize(), true);
    expect(model.selectedIds, {'a', 'b', 'c'});
    final replacement = sampleTree()..remove('b');
    model.bindTree(replacement);
    expect(model.selectedRoots.single, same(replacement.getNode('branch')));
    expect(model.selectedIds, {'a'});
    expect(model.synchronize(), false);
    replacement.remove('branch');
    model.synchronize();
    expect(model.selectedRoots, isEmpty);
  });

  test('跨树选择和重复标识被拒绝，失败时保留已有选择', () {
    final tree = sampleTree();
    final model = TreeSelectionModel(tree, nodeIdGetter: nodeId);
    addTearDown(model.dispose);
    model.add(nodes: [tree.root!]);
    expect(() => model.add(nodes: [tree.getNode('a')!, sampleTree().root!]), throwsArgumentError);
    expect(model.selectedIds, {'root'});
    expect(() => TreeSelectionModel(tree, nodeIdGetter: (_) => 'duplicate'), throwsArgumentError);
  });

  test('路径经过最近公共祖先且保留原节点引用', () {
    final tree = sampleTree();
    final a = tree.getNode('a')!;
    expect(treeNodePath(a, tree.getNode('other')!).map(nodeId), ['a', 'branch', 'root', 'other']);
    expect(treeNodePath(a, a), [a]);
    expect(treeNodePath(a, sampleTree().root!), isEmpty);
  });

  test('展开模型支持初始深度、局部覆盖与揭示祖先，不修改原树', () {
    final tree = sampleTree();
    final expansion = TreeExpansionController<String>(nodeIdGetter: nodeId, initialDepth: 1);
    addTearDown(expansion.dispose);
    expect(expansion.isExpanded(tree.root!), true);
    expect(expansion.isExpanded(tree.getNode('branch')!), false);
    expansion.reveal(tree.getNode('a')!);
    expect(expansion.isExpanded(tree.getNode('branch')!), true);
    expansion.collapseAll();
    expect(expansion.isExpanded(tree.root!), false);
    expansion.expandAll();
    expect(expansion.isExpanded(tree.getNode('branch')!), true);
    expansion.reset();
    expect(expansion.isExpanded(tree.getNode('branch')!), false);
    expect(tree.childrenCount, 5);
  });

  testWidgets('统一命中支持层叠顺序、深度优先与直接子分组', (tester) async {
    final scene = await showTree(tester, overlay: true);
    final position = scene.position('a');
    final hits = const TreeHitTester<String>().hitTestAll(scene.views, position);
    expect(hits.first.view, same(scene.views.last));
    final hit =
        const TreeHitTester<String>(markId: 'tree').hitTest(scene.views, position)! as TreeNodeHitResult<String>;
    expect(hit.node.data, 'a');
    expect(hit.localPosition, scene.element('a').boundary.boxCenter);
    scene.element('root').drawOrder = 999;
    scene.view.setNodeSet(scene.view.renderData!.vertexElementList);
    final top = const TreeHitTester<String>(
      markId: 'tree',
      strategy: TreeHitStrategy.topmost,
    ).hitTest(scene.views, position)!;
    expect((top as TreeNodeHitResult<String>).node.data, 'root');
    expect(
      (const TreeHitTester<String>(markId: 'tree').hitTest(scene.views, position)! as TreeNodeHitResult<String>)
          .node
          .data,
      'a',
    );
    final group = const TreeHitTester<String>(
      markId: 'tree',
      strategy: TreeHitStrategy.directChild,
    ).hitTest(scene.views, position)!;
    expect((group as TreeNodeHitResult<String>).node.data, 'branch');
    await scene.close(tester);
  });

  testWidgets('隐藏父节点不参与命中，分组策略仍能从叶子提升目标', (tester) async {
    final scene = await showTree(tester, onlyDrawLeaf: true);
    final hits = const TreeHitTester<String>().hitTestAll(scene.views, scene.position('a'));
    expect(hits.whereType<TreeNodeHitResult<String>>().map((hit) => hit.node.data), ['a']);
    final group =
        const TreeHitTester<String>(strategy: TreeHitStrategy.directChild).hitTest(scene.views, scene.position('a'))!
            as TreeNodeHitResult<String>;
    expect(group.node.data, 'branch');
    expect(group.isCurrent, true);
    await scene.close(tester);
  });

  testWidgets('命中坐标包含相机变换，布局与下钻变化立即使旧命中失效', (tester) async {
    final scene = await showTree(tester);
    const hitTester = TreeHitTester<String>();
    final camera = scene.view.coord.worldCamera!;
    camera.zoomAtView(1.5, Offset.zero);
    camera.scrollTo(const Offset(10, 10));
    await tester.pumpAndSettle();
    final hit = hitTester.hitTest(scene.views, scene.position('a'))! as TreeNodeHitResult<String>;
    expect(hit.localPosition.dx, closeTo(scene.element('a').boundary.boxCenter.dx, 1e-8));
    scene.view.mark.drillController.drillTo(scene.node('branch'));
    expect(hit.isCurrent, false);
    await tester.pumpAndSettle();
    final current = hitTester.hitTest(scene.views, scene.position('a'))! as TreeNodeHitResult<String>;
    final selection = TreeSelectionModel(scene.tree, nodeIdGetter: nodeId);
    addTearDown(selection.dispose);
    expect(selection.selectHit(hit), false);
    expect(selection.selectHit(current), true);
    scene.view.requestLayout(LayoutReason.other);
    await tester.pumpAndSettle();
    expect(current.isCurrent, false);
    await scene.close(tester);
  });

  testWidgets('统一命中可返回连线快照，节点与连线相交时优先节点', (tester) async {
    final scene = await showTree(
      tester,
      layout: TidyTreeLayout<String>.uniform(fitMode: TreeFitMode.none, padding: 12),
    );
    final runtime = scene.view.renderData!;
    const hitTester = TreeHitTester<String>(includeEdges: true);
    final nodeHits = hitTester.hitTestAll(scene.views, scene.position('a'));
    expect(nodeHits.first, isA<TreeNodeHitResult<String>>());
    expect(nodeHits.whereType<TreeEdgeHitResult<String>>(), isNotEmpty);
    final edge = runtime.edgeMap[scene.node('root')]![scene.node('branch')]!;
    final line = edge.attr as LineLayoutAttr;
    final midpoint = Offset((line.startX + line.endX) / 2, (line.startY + line.endY) / 2);
    final hit = hitTester.hitTest(scene.views, scene.view.localToGlobal(midpoint, includeScroll: true))!;
    expect(hit, isA<TreeEdgeHitResult<String>>());
    expect(hit.element, same(edge));
    expect(hit.isCurrent, true);
    scene.view.requestLayout(LayoutReason.other);
    await tester.pumpAndSettle();
    expect(hit.isCurrent, false);
    await scene.close(tester);
  });
}
