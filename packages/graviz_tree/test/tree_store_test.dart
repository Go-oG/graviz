import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';
import 'package:graviz_tree/src/tree/tree_store.dart';

import 'support/tree_scene.dart';

Tree<String> _balanced() {
  final tree = Tree<String>()..add(null, '0');
  for (var i = 1; i < 1300; i++) {
    tree.add(((i - 1) ~/ 4).toString(), i.toString());
  }
  return tree;
}

void main() {
  testWidgets('Packed spatial queries match a scan after moving, removing and re-adding elements', (tester) async {
    final scene = await showTree(tester, tree: _balanced(), layout: TidyTreeLayout<String>.uniform(fitMode: TreeFitMode.none));
    final elements = scene.view.getAllElements().toList();
    final store = TreeElementStore()
      ..addAll(elements)
      ..addAll(elements.take(10));
    final random = math.Random(25);
    void check() {
      expect(store.elementAllCount, elements.length);
      for (var i = 0; i < 32; i++) {
        final center = elements[random.nextInt(elements.length)].boundary.boxCenter;
        final rect = Rect.fromCircle(center: center, radius: 1 + random.nextDouble() * 45);
        final matches = elements.where((e) {
          final b = e.paintBounds;
          return b.left <= rect.right && b.right >= rect.left && b.top <= rect.bottom && b.bottom >= rect.top;
        }).toSet();
        expect(store.search(rect).toSet(), matches);
        expect(store.hasValueInRange(rect), matches.isNotEmpty);
        final target = matches.firstOrNull;
        expect(store.searchOnly(rect, (e) => identical(e, target)), target);
      }
    }

    check();
    final moved = scene.element('900');
    final previous = store.getBounds(moved);
    moved.shape = CircleShape(center: const Offset(-153, -202), radius: 5);
    store.update(moved);
    expect(store.getBounds(moved), isNot(previous));
    expect(store.search(Rect.fromCircle(center: moved.boundary.boxCenter, radius: 2)), contains(moved));
    final removed = elements.sublist(90, 300);
    elements.removeRange(90, 300);
    store.removeAll(removed);
    expect(store.getBounds(removed.first), isNull);
    check();
    store.add(removed.first);
    store.addAll(removed.skip(1));
    elements.addAll(removed);
    check();
    store.clear();
    expect(store.search(const Rect.fromLTRB(-1e8, -1e8, 1e8, 1e8)), isEmpty);
    await scene.close(tester);
  });

  testWidgets('An outdated async shape cannot commit over a newer expansion', (tester) async {
    final expansion = TreeExpansionController<String>(nodeIdGetter: nodeId);
    addTearDown(expansion.dispose);
    final shape = _DelayedCircle();
    final scene = await showTree(
      tester,
      tree: _balanced(),
      expansion: expansion,
      layout: TidyTreeLayout<String>.uniform(fitMode: TreeFitMode.none),
      shape: shape,
    );
    final view = scene.view;
    var changes = 0;
    view.layoutChanges.addListener(() => changes++);
    final gate = Completer<void>();
    shape.gate = gate;
    expansion.collapse(scene.node('1'));
    await tester.pump();
    expect(shape.gate, isNull);
    expect(changes, 0);
    expansion.expand(scene.node('1'));
    await tester.pumpAndSettle();
    expect(changes, 1);
    final current = view.renderData;
    gate.complete();
    await tester.pumpAndSettle();
    expect(changes, 1);
    expect(view.renderData, same(current));
    expect(view.elementStore.elementAllCount, 2599);
    expect((scene.element('0').shape as CircleShape).radius, 4);
    await scene.close(tester);
  });

  testWidgets('Static tree commits exactly once per fold and restores hit targets, styles and LOD', (tester) async {
    final tree = _balanced();
    final expansion = TreeExpansionController<String>(nodeIdGetter: nodeId);
    addTearDown(expansion.dispose);
    final scene = await showTree(
      tester,
      tree: tree,
      expansion: expansion,
      layout: TidyTreeLayout<String>.uniform(fitMode: TreeFitMode.none),
      minSubtreeExtent: 25,
      lineStyle: const TreeLinkStyle(TreeLink.cubic),
    );
    final view = scene.view;
    expect(view.elementStore, isA<TreeElementStore>());
    final branch = scene.node('1');
    final hidden = scene.node('5');
    var changes = 0;
    view.layoutChanges.addListener(() => changes++);
    for (var i = 0; i < 4; i++) {
      expansion.toggle(branch);
      await tester.pumpAndSettle();
      expect(changes, i + 1);
      final n = tree.childrenCount - (i.isEven ? branch.descendantCount : 0);
      expect(view.elementStore.elementAllCount, 2 * n - 1);
      expect(view.isRenderNode(hidden), i.isOdd);
      if (i.isOdd) {
        final element = scene.element('5');
        expect(view.hitTestElements(element.boundary.boxCenter), contains(element));
        expect(view.renderData!.edgeMap[branch]![hidden]!.shape, isA<TreeEdgeShape>());
      } else {
        expect(scene.element('5').shape, isA<EmptyShape>());
      }
    }
    view.coord.worldCamera!.zoomAtView(0.2);
    await tester.pumpAndSettle();
    final active = view.getAllElements().toSet();
    expect(active.length, lessThan(view.elementStore.elementAllCount));
    expect(active.whereType<LeafElement>().length, greaterThan(256));
    final viewport = RectBoundary.fromLTWH(-100000, -100000, 200000, 200000);
    expect(view.queryDrawElements(viewport).toSet(), active);
    final moved = scene.element('1');
    moved.shape = CircleShape(center: const Offset(-400, -400), radius: 4);
    moved.invalidate();
    expect(view.queryDrawElements(RectBoundary.fromLTWH(-410, -410, 20, 20)), contains(moved));
    view.coord.worldCamera!.zoomAtView(1);
    await tester.pumpAndSettle();
    expect(view.getAllElements().length, view.elementStore.elementAllCount);
    await scene.close(tester);
  });
}

class _DelayedCircle extends ShapeSpec {
  _DelayedCircle() : super('delayedCircle');

  Completer<void>? gate;

  @override
  FutureOr<Shape> build(MarkView view, ShapeDesc desc) {
    final center = desc.boundary.boxCenter;
    final wait = gate;
    if (wait != null && (desc.datum!.origin as TreeNode<String>).data == '0') {
      gate = null;
      return wait.future.then((_) => CircleShape(center: center, radius: 100));
    }
    return CircleShape(center: center, radius: 4);
  }
}
