import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import 'support/tree_scene.dart';

void main() {
  testWidgets('释放隐藏父节点图形后仍能通过布局范围聚焦', (tester) async {
    final focus = TreeFocusInteraction<String>();
    final scene = await showTree(tester, onlyDrawLeaf: true, interactions: [focus]);
    expect(scene.element('branch').shape, isA<EmptyShape>());
    expect(focus.focusNode(scene.node('branch')), true);
    await tester.pumpAndSettle();
    expect(scene.element('branch').shape, isA<EmptyShape>());
    await scene.close(tester);
  });

  testWidgets('深度限制前移到渲染资源生成，逻辑后代仍保留', (tester) async {
    final scene = await showTree(
      tester,
      maxVisibleDepth: 1,
      onlyDrawLeaf: true,
      label: DataLabel(text: (_) => const LabelData([LabelItem('不绘制的标签')])),
    );
    expect(scene.view.renderData!.vertexElementList.length, 2);
    expect(scene.element('a').shape, isA<EmptyShape>());
    expect(scene.element('branch').shape, isNot(isA<EmptyShape>()));
    expect(scene.view.renderData!.vertexNodeMap.length, 5);
    expect(scene.view.renderData!.vertexNodeMap.values.expand((e) => e.labels), isEmpty);
    await scene.close(tester);
  });

  testWidgets('子树 LOD 随缩放恢复细节并同步命中可见性', (tester) async {
    final scene = await showTree(tester, layout: TreeD3Layout<String>(), minSubtreeExtent: 100);
    final view = scene.view;
    view.coord.worldCamera!.zoomAtView(0.01);
    await tester.pumpAndSettle();
    expect(view.getAllElements().whereType<LeafElement>().length, 1);
    expect(view.isRenderNode(scene.node('a')), false);
    expect(view.hitTestElements(scene.element('a').boundary.boxCenter), isNot(contains(scene.element('a'))));
    view.coord.worldCamera!.zoomAtView(10);
    await tester.pumpAndSettle();
    expect(view.isRenderNode(scene.node('a')), true);
    expect(view.getAllElements().whereType<LeafElement>().length, 5);
    await scene.close(tester);
  });

  testWidgets('局部移动叶节点后立即更新子树细节与绘制索引', (tester) async {
    final scene = await showTree(tester, layout: TreeD3Layout<String>(), minSubtreeExtent: 10000);
    final view = scene.view;
    final node = scene.node('a');
    final element = scene.element('a');
    final originalCenter = element.boundary.boxCenter;
    const position = Offset(100000, 100000);
    final viewport = RectBoundary.fromRect(Rect.fromCircle(center: position, radius: 8));
    expect(view.isRenderNode(node), false);

    element.shape = CircleShape(center: position, radius: 4);
    element.invalidate();
    expect(view.hitTestElements(position), contains(element));
    expect(view.queryDrawElements(viewport), contains(element));

    element.shape = CircleShape(center: originalCenter, radius: 4);
    element.invalidate();
    expect(view.isRenderNode(node), false);
    expect(view.queryDrawElements(viewport), isNot(contains(element)));
    await scene.close(tester);
  });

  testWidgets('同级缩放下视口标签变宽会更新子树可见性', (tester) async {
    var text = '短';
    final scene = await showTree(
      tester,
      layout: TreeD3Layout<String>(),
      minSubtreeExtent: 1000,
      label: DataLabel(maxVisibleCount: 10, text: (_) => LabelData([LabelItem(text)])),
    );
    final view = scene.view;
    expect(view.isRenderNode(scene.node('branch')), false);
    text = '长标签' * 100;
    view.coord.xViewPort.scrollByView(1);
    await tester.pumpAndSettle();
    expect(view.isRenderNode(scene.node('branch')), true);
    await scene.close(tester);
  });

  testWidgets('选中节点的连线包括两个端点均可见的跨分支连线', (tester) async {
    final scene = await showTree(tester, layout: TreeD3Layout<String>());
    final data = scene.view.renderData!;
    final branch = scene.node('branch');
    final leaf = scene.node('a');
    final other = scene.node('other');
    final selected = {branch, leaf, other};
    final treeEdge = data.edgeMap[branch]![leaf]!;
    expect(data.edgesWithin(selected), [treeEdge]);
    data.edgeOf(leaf, other);
    final crossEdge = data.edgeMap[leaf]![other]!;
    expect(data.edgesWithin(selected), unorderedEquals([treeEdge, crossEdge]));
    expect(data.edgesWithin({branch, leaf}), [treeEdge]);
    await scene.close(tester);
  });

  testWidgets('标签预算只准备可见标签，缩小时释放标签资源', (tester) async {
    final scene = await showTree(
      tester,
      layout: TreeD3Layout<String>(),
      label: DataLabel(maxVisibleCount: 2, minVisibleScale: 0.5, text: (_) => const LabelData([LabelItem('节点')])),
    );
    final elements = scene.view.renderData!.vertexNodeMap.values;
    expect(elements.expand((e) => e.labels).length, lessThanOrEqualTo(2));
    expect(elements.expand((e) => e.labels), isNotEmpty);
    scene.view.coord.worldCamera!.zoomAtView(0.1);
    await tester.pumpAndSettle();
    expect(elements.expand((e) => e.labels), isEmpty);
    await scene.close(tester);
  });

  testWidgets('深树可见性按节点遍历一次，折叠与展开立即使缓存失效', (tester) async {
    final tree = Tree<String>()..add(null, '0');
    for (var i = 1; i < 128; i++) {
      tree.add('${i - 1}', '$i');
    }
    final expansion = _CountingExpansion();
    addTearDown(expansion.dispose);
    final scene = await showTree(tester, tree: tree, layout: TreeD3Layout<String>(), expansion: expansion);
    final runtime = scene.view.renderData!;
    final nodes = runtime.unmodifiedVertices;

    expansion.checks = 0;
    expect(runtime.vertexElementList, hasLength(128));
    expect(expansion.checks, lessThanOrEqualTo(128));
    expansion.checks = 0;
    expect(runtime.edgeElementList, hasLength(127));
    expect(expansion.checks, lessThanOrEqualTo(128));

    scene.view.isRenderNode(nodes.last);
    expansion.checks = 0;
    for (var frame = 0; frame < 10; frame++) {
      for (final node in nodes) {
        expect(scene.view.isRenderNode(node), true);
      }
    }
    expect(expansion.checks, 0);

    expansion.collapse(scene.node('1'));
    expect(scene.view.isRenderNode(scene.node('127')), false);
    expect(scene.view.isRenderNode(scene.node('1')), true);
    await tester.pumpAndSettle();
    expect(scene.view.renderData!.vertexElementList, hasLength(2));
    expansion.expand(scene.node('1'));
    expect(scene.view.isRenderNode(scene.node('127')), true);
    await tester.pumpAndSettle();
    expect(scene.view.renderData!.vertexElementList, hasLength(128));
    await scene.close(tester);
  });

  testWidgets('静态树平移缩放复用绘制指令，脏区与资源释放后重新记录', (tester) async {
    final scene = await showTree(tester, layout: TreeD3Layout<String>());
    final view = scene.view;
    final element = scene.element('root');
    final shape = _CountingCircle(center: element.boundary.boxCenter);
    element.shape = shape;
    view.elementStore.update(element);
    view.repaint();
    await tester.pumpAndSettle();
    expect(shape.draws, 1);

    view.coord.xViewPort.scrollByView(12);
    view.coord.worldCamera!.zoomAtView(1.2);
    await tester.pumpAndSettle();
    expect(shape.draws, 1);

    view.repaint(dirty: [element.boundary.asRect]);
    await tester.pumpAndSettle();
    expect(shape.draws, 2);

    (view as TreeView<String>).releaseTileCache();
    view.coord.repaint();
    await tester.pumpAndSettle();
    expect(shape.draws, 3);
    await scene.close(tester);
  });

  testWidgets('大树局部修改只重录相交世界瓦片', (tester) async {
    final tree = Tree<String>()..add(null, 'root');
    for (var i = 0; i < 160; i++) {
      tree.add('root', 'n$i');
    }
    final scene = await showTree(tester, tree: tree, layout: TreeD3Layout<String>());
    final view = scene.view;
    expect(view.elementStore.elementAllCount, greaterThan(256));
    final left = scene.element('n0');
    final right = scene.element('n1');
    final leftShape = _CountingCircle(center: const Offset(50, 50));
    final rightShape = _CountingCircle(center: const Offset(1050, 50));
    left.shape = leftShape;
    right.shape = rightShape;
    view.elementStore.update(left);
    view.elementStore.update(right);
    view.repaint();
    await tester.pumpAndSettle();
    void draw() {
      final recorder = PictureRecorder();
      view.onDrawElements(Canvas2.from(() {}, Canvas(recorder)), RectBoundary.fromLTWH(0, 0, 1536, 100));
      recorder.endRecording().dispose();
    }

    draw();
    final leftDraws = leftShape.draws;
    final rightDraws = rightShape.draws;
    expect(rightDraws, greaterThan(0));
    draw();
    expect(leftShape.draws, leftDraws);
    expect(rightShape.draws, rightDraws);
    left.invalidate();
    await tester.pumpAndSettle();
    draw();
    expect(leftShape.draws, leftDraws + 1);
    expect(rightShape.draws, rightDraws);

    // 同一帧的局部重绘应保留交互触发的全量失效
    view.incrementInteractionVersion();
    left.invalidate();
    await tester.pumpAndSettle();
    draw();
    expect(leftShape.draws, leftDraws + 2);
    expect(rightShape.draws, rightDraws + 1);
    await scene.close(tester);
  });

  testWidgets('直接绘制时响应标签和版本变化，每次变化只重录一次', (tester) async {
    final scene = await showTree(tester, layout: TreeD3Layout<String>());
    final view = scene.view;
    final element = scene.element('root');
    final shape = _CountingCircle(center: element.boundary.boxCenter);
    element.shape = shape;
    element.invalidate();
    await tester.pumpAndSettle();

    void draw() {
      final recorder = PictureRecorder();
      view.onDrawElements(Canvas2.from(() {}, Canvas(recorder)), RectBoundary.fromRect(view.visibleContentBox));
      recorder.endRecording().dispose();
    }

    for (final change in <void Function()>[
      () => view.syncElementLabel(element),
      view.incrementPaintVersion,
      view.resetPaintVersion,
      view.incrementInteractionVersion,
      view.resetInteractionVersion,
    ]) {
      final before = shape.draws;
      change();
      draw();
      draw();
      expect(shape.draws, before + 1);
    }
    await scene.close(tester);
  });

  testWidgets('树连线同步创建形状与样式，避免每条边产生微任务', (tester) async {
    final scene = await showTree(tester, layout: TreeD3Layout<String>());
    final edge = scene.view.renderData!.edgeElementList.first;
    expect(edge.syncShape(scene.view), isNot(isA<Future<void>>()));
    expect(edge.syncStyle(), isNot(isA<Future<void>>()));
    await scene.close(tester);
  });

  test('树图默认启用缓存，复制配置保留显式缓存选项', () {
    final provider = ConstTreeDataProvider(sampleTree(), idGetter: nodeId);
    addTearDown(provider.dispose);
    final defaultMark = TreeMark<String>(dataProvider: provider, layout: TreeD3Layout<String>());
    expect(defaultMark.tileCache, true);
    final treeMark = TreeMark<String>(
      dataProvider: provider,
      layout: TreeD3Layout<String>(),
      tileCache: false,
      dash: const [3, 2],
      defaultShape: ShapeSpec.rect,
    );
    final treemapMark = TreeMapMark<String>(
      dataProvider: provider,
      transformLayout: RectTreeMapLayout<String>(layout: const SquareLayout(), valueFun: (_) => 1),
      tileCache: false,
      dash: const [3, 2],
      defaultShape: ShapeSpec.circle,
    );
    for (final mark in [treeMark, treemapMark]) {
      final copy = mark.copyWith(id: 'copy', coordId: 'coord', encoders: mark.encoders, dataProvider: provider);
      expect(copy.tileCache, false);
      expect(copy.dash, mark.dash);
      expect(copy.defaultShape, mark.defaultShape);
    }
  });
}

class _CountingExpansion extends TreeExpansionController<String> {
  int checks = 0;

  _CountingExpansion() : super(nodeIdGetter: nodeId);

  @override
  bool isExpanded(TreeNode<String> node) {
    checks++;
    return super.isExpanded(node);
  }
}

class _CountingCircle extends CircleShape {
  int draws = 0;

  _CountingCircle({required super.center}) : super(radius: 4);

  @override
  void onDrawArea(Canvas2 canvas, Paint paint) {
    draws++;
    super.onDrawArea(canvas, paint);
  }
}
