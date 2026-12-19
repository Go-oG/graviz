import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide isTrue;
import 'package:graviz_tree/graviz_tree.dart';

import 'support/tree_scene.dart';

void main() {
  testWidgets('增量高亮切换保留共享与既有状态并在 LOD 缩放后正确同步', (tester) async {
    final hoverA = TreeRelationHighlightInteraction<String>(dimOthers: true);
    final hoverB = TreeRelationHighlightInteraction<String>(
      dimOthers: false,
      scope: TreeRelationScope.descendants,
    );
    final scene = await showTree(
      tester,
      layout: TidyTreeLayout<String>.uniform(fitMode: TreeFitMode.none),
      minSubtreeExtent: 100,
      interactions: [hoverA, hoverB],
    );
    final view = scene.view;
    view.coord.worldCamera!.zoomAtView(10);
    await tester.pumpAndSettle();

    scene.element('other').addState(NodeState.active);
    hoverA.highlightNode(view, scene.node('a'));
    expect(_nodesWithState(scene, NodeState.active), {'root', 'branch', 'a', 'other'});
    expect(_nodesWithState(scene, NodeState.inactive), {'b', 'other'});

    // 连续切换触发 dimOthers=true 增量差量路径
    hoverA.highlightNode(view, scene.node('b'));
    expect(_nodesWithState(scene, NodeState.active), {'root', 'branch', 'b', 'other'});
    expect(_nodesWithState(scene, NodeState.inactive), {'a', 'other'});

    // 第二个交互 (dimOthers=false) 叠加并释放
    hoverB.highlightNode(view, scene.node('branch'));
    expect(_nodesWithState(scene, NodeState.active), {'root', 'branch', 'a', 'b', 'other'});
    hoverB.clear();
    expect(_nodesWithState(scene, NodeState.active), {'root', 'branch', 'b', 'other'});
    expect(_nodesWithState(scene, NodeState.inactive), {'a', 'other'});

    // 缩放触发 LOD 变化后再切换，不能复用过期增量缓存
    view.coord.worldCamera!.zoomAtView(0.01);
    await tester.pumpAndSettle();
    hoverA.highlightNode(view, scene.node('root'));
    expect(scene.element('root').containsState(NodeState.active), true);

    hoverA.clear();
    expect(_nodesWithState(scene, NodeState.active), {'other'});
    expect(_nodesWithState(scene, NodeState.inactive), isEmpty);
    await scene.close(tester);
  });

  testWidgets('LOD 往返缩放复用缓存且全量可见时不重复建索引', (tester) async {
    final scene = await showTree(tester, layout: TidyTreeLayout<String>.uniform(fitMode: TreeFitMode.none), minSubtreeExtent: 100);
    final view = scene.view;
    final camera = view.coord.worldCamera!;

    camera.zoomAtView(0.01);
    await tester.pumpAndSettle();
    expect(view.getAllElements().whereType<LeafElement>().length, 1);

    camera.zoomAtView(10);
    await tester.pumpAndSettle();
    expect(view.getAllElements().whereType<LeafElement>().length, 5);

    // 再次缩回 0.01 应命中 LOD 缓存并返回一致结果
    camera.zoomAtView(0.01);
    await tester.pumpAndSettle();
    expect(view.getAllElements().whereType<LeafElement>().length, 1);
    expect(view.isRenderNode(scene.node('a')), false);

    // 再次放大回 10 恢复全部节点
    camera.zoomAtView(10);
    await tester.pumpAndSettle();
    expect(view.getAllElements().whereType<LeafElement>().length, 5);
    expect(view.isRenderNode(scene.node('a')), true);
    await scene.close(tester);
  });

  testWidgets('空间索引框选支持 intersect/center/contain 与 directChild 策略', (tester) async {
    final scene = await showTree(tester, onlyDrawLeaf: true);
    final view = scene.view;
    final rectA = InteractionUtil.localRectToGlobal(view, scene.element('a').boundary.asRect);
    const testerDeep = TreeHitTester<String>();
    const testerDirect = TreeHitTester<String>(strategy: TreeHitStrategy.directChild);

    expect(testerDeep.hitTestRect([view], Rect.zero), isEmpty);
    expect(
      testerDeep.hitTestRect([view], rectA.deflate(1), strategy: BrushHitStrategy.intersect).map((e) => e.node.data),
      contains('a'),
    );
    expect(
      testerDeep.hitTestRect([view], rectA.deflate(1), strategy: BrushHitStrategy.center).map((e) => e.node.data),
      ['a'],
    );
    expect(
      testerDeep.hitTestRect([view], rectA.inflate(1), strategy: BrushHitStrategy.contain).map((e) => e.node.data),
      contains('a'),
    );
    expect(
      testerDirect.hitTestRect([view], rectA.deflate(1), strategy: BrushHitStrategy.center).map((e) => e.node.data),
      ['branch'],
    );
    await scene.close(tester);
  });

  test('TreeDrillController.synchronize 快慢路径在同树、删分支与换树时保持一致', () {
    final tree = sampleTree();
    final ctrl = TreeDrillController<String>();
    addTearDown(ctrl.dispose);

    // 未下钻首次同步：设置 initialRoot 为 tree.root
    expect(ctrl.synchronize(tree, nodeId, notify: false), true);
    expect(ctrl.initialRoot, same(tree.root));
    // 同树重复同步命中 O(1) 快路径
    expect(ctrl.synchronize(tree, nodeId, notify: false), false);

    // 下钻后同树同步命中 O(1) 快路径
    ctrl.drillTo(tree.getNode('branch')!);
    expect(ctrl.synchronize(tree, nodeId, notify: false), false);

    // 删除下钻目标分支后应正确回退
    tree.remove('branch');
    expect(ctrl.synchronize(tree, nodeId, notify: false), true);
    expect(ctrl.breadcrumb, [tree.root]);
    expect(ctrl.hasDrilled, false);

    // 替换为新树实例时应重新绑定节点引用
    final replacement = sampleTree();
    ctrl.drillTo(tree.root!);
    expect(ctrl.synchronize(replacement, nodeId, notify: false), true);
    expect(ctrl.initialRoot, same(replacement.root));
  });

  test('TidyTree layered 混合宽树（大量叶节点 + 深层子树）保持非重叠且居中', () {
    final tree = Tree<String>()..add(null, 'root');
    for (var i = 0; i < 200; i++) {
      tree.add('root', 'l$i');
    }
    tree.add('root', 'deep');
    tree.add('deep', 'deepLeaf');

    final layout = TidyTreeLayout<String>.layered(fitMode: TreeFitMode.none);
    final mark = TreeMark<String>(
      layout: layout,
      dataProvider: ConstTreeDataProvider(tree, idGetter: nodeId),
    );
    addTearDown(mark.dataProvider.dispose);
    final context = _DummyContext();
    final vertices = <TreeNode<String>, LeafElement>{};
    var idx = 0;
    tree.visitBefore((node) {
      vertices[node] = LeafElement(
        context,
        datum: Datum(
          node.data,
          mark: mark,
          markIndex: 0,
          rowData: DataRow.of(rawData: node, index: idx),
          index: idx,
        ),
      );
      idx++;
      return VisitResult.continueVisit;
    });
    final rt = TreeLayoutRuntime<String, Rect2LayoutAttr, LineLayoutAttr>(
      context: context,
      mark: mark,
      data: tree,
      vertexNodeMap: vertices,
      vertexBuilder: layout.generateNodeAttr,
      edgeBuilder: layout.generateEdgeAttr,
      nodeIdGetter: nodeId,
    );
    layout.onLayout(
      _DummyView(const Size(4000, 300), context),
      rt,
      LayoutCallback(
        onRepaint: () {},
        onLayoutEnd: () {},
        onRebuildNodesShape: () async {},
        onUpdateNodesShapePosition: () {},
      ),
    );

    final firstLeaf = rt[tree.getNode('l0')!];
    final lastLeaf = rt[tree.getNode('deepLeaf')!];
    final rootAttr = rt[tree.root!];
    expect(rootAttr.x, closeTo((firstLeaf.x + lastLeaf.x) / 2, 1e-8));
    expect(rt[tree.getNode('deep')!].x, closeTo(lastLeaf.x, 1e-8));
    for (var i = 1; i < 200; i++) {
      expect(rt[tree.getNode('l$i')!].x, greaterThan(rt[tree.getNode('l${i - 1}')!].x));
    }
  });

  test('PackLayoutAttr.toShape 同步返回图形避免微任务开销', () {
    final attr = PackLayoutAttr()
      ..x = 10
      ..y = 20
      ..r = 5;
    final shape = attr.toShape(_DummyCoordView(), _DummyElement(), ShapeSpec.circle, const NormalLineStyle(), const []);
    expect(shape, isA<CircleShape>());
    expect(shape, isNot(isA<Future<Shape>>()));
  });
}

Set<String> _nodesWithState(TreeScene scene, NodeState state) => scene.view.renderData!.vertexNodeMap.entries
    .where((entry) => entry.value.containsState(state))
    .map((entry) => entry.key.data)
    .toSet();

class _DummyView implements CoreMarkView {
  @override
  final Size size;
  @override
  final Context context;
  _DummyView(this.size, this.context);
  @override
  double get width => size.width;
  @override
  double get height => size.height;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DummyCoordView implements CoreMarkView {
  @override
  Offset convert(Normalized x, Normalized y) => Offset(x.value, y.value);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DummyElement implements MarkElement {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DummyContext implements Context {
  @override
  double get devicePixelRatio => 1;
  @override
  ChartOption get option => ChartOption(marks: const []);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
