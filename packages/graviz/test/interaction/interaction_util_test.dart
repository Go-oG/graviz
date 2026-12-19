import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';

void main() {
  group('InteractionUtil', () {
    test('根据坐标系和交互转置配置解析方向', () {
      final normal = GridCoordView(_FakeContext(), Cartesian());
      final transposed = GridCoordView(
        _FakeContext(),
        Cartesian(transposed: true),
      );

      expect(
        InteractionUtil.resolveInteractionAxis(normal, AxisDim.x),
        AxisDim.x,
      );
      expect(
        InteractionUtil.resolveInteractionAxis(transposed, AxisDim.x),
        AxisDim.y,
      );
      expect(
        InteractionUtil.resolveInteractionAxis(
          normal,
          AxisDim.x,
          transposed: true,
        ),
        AxisDim.y,
      );
    });

    test('按视图查找命中元素并建立反向索引', () {
      final firstElement = _FakeElement();
      final secondElement = _FakeElement();
      final hitView = _FakeMarkView(
        globalBox: const Rect.fromLTWH(10, 20, 100, 80),
        elements: [firstElement, secondElement],
      );
      final missedView = _FakeMarkView(
        globalBox: const Rect.fromLTWH(200, 200, 40, 40),
        elements: [_FakeElement()],
      );

      final hitMap = InteractionUtil.hitElementsByView([
        hitView,
        missedView,
      ], const Offset(30, 40));
      final elementViewMap = InteractionUtil.elementViewMap([hitView]);

      expect(hitMap, {
        hitView: [firstElement, secondElement],
      });
      expect(elementViewMap[firstElement], same(hitView));
      expect(elementViewMap[secondElement], same(hitView));
    });

    test('在视图局部和全局坐标系之间转换矩形', () {
      final view = _FakeMarkView(
        globalBox: const Rect.fromLTWH(10, 20, 100, 80),
        elements: const [],
      );
      const globalRect = Rect.fromLTRB(15, 26, 35, 46);
      const localRect = Rect.fromLTRB(5, 6, 25, 26);

      expect(InteractionUtil.globalRectToLocal(view, globalRect), localRect);
      expect(InteractionUtil.localRectToGlobal(view, localRect), globalRect);
    });

    test('按视图批量重绘脏区', () {
      final view = _FakeMarkView(globalBox: Rect.zero, elements: const []);
      const dirty = [Rect.fromLTWH(1, 2, 3, 4)];

      InteractionUtil.repaintDirty({view: dirty});

      expect(view.repainted, dirty);
    });

    test('只扩展视口最大缩放倍数', () {
      final viewport = FiniteViewport(viewSize: 100, maxZoom: 2);

      InteractionUtil.expandViewportMaxZoom(
        viewport,
        NormalizedRange.of(0.25, 0.5),
      );
      expect(viewport.maxZoom, 4);

      InteractionUtil.expandViewportMaxZoom(
        viewport,
        NormalizedRange.of(0.1, 0.9),
      );
      expect(viewport.maxZoom, 4);
    });
  });

  group('BrushUtil', () {
    test('根据 brush 模式过滤有效控制点', () {
      const handles = {
        BrushHitPart.selection,
        BrushHitPart.left,
        BrushHitPart.right,
        BrushHitPart.top,
        BrushHitPart.bottom,
        BrushHitPart.topLeft,
      };

      expect(BrushUtil.effectiveHandlesForMode(BrushMode.x, handles), {
        BrushHitPart.selection,
        BrushHitPart.left,
        BrushHitPart.right,
      });
      expect(BrushUtil.effectiveHandlesForMode(BrushMode.y, handles), {
        BrushHitPart.selection,
        BrushHitPart.top,
        BrushHitPart.bottom,
      });
      expect(
        BrushUtil.effectiveHandlesForMode(BrushMode.xy, handles),
        same(handles),
      );
      expect(BrushHitPart.topLeft.isHandle, true);
      expect(BrushHitPart.selection.isHandle, false);
    });

    test('支持统一的矩形与区间命中策略判定', () {
      const selection = Rect.fromLTRB(10, 10, 30, 30);
      const inside = Rect.fromLTRB(12, 12, 20, 20);
      const overlap = Rect.fromLTRB(25, 25, 40, 40);

      expect(BrushUtil.matchesRect(inside, selection, BrushHitStrategy.contain), true);
      expect(BrushUtil.matchesRect(overlap, selection, BrushHitStrategy.contain), false);
      expect(BrushUtil.matchesRect(overlap, selection, BrushHitStrategy.intersect), true);
      expect(BrushUtil.matchesRect(overlap, selection, BrushHitStrategy.center), false);

      expect(BrushUtil.matchesRange(0.2, 0.4, 0.1, 0.5, BrushHitStrategy.contain), true);
      expect(BrushUtil.matchesRange(0.4, 0.8, 0.1, 0.5, BrushHitStrategy.intersect), true);
      expect(BrushUtil.matchesRange(0.4, 0.8, 0.1, 0.5, BrushHitStrategy.center), false);
    });

    test('刷选高亮沿用屏幕矩形的半开边界，数据域则包含端点', () {
      const selection = Rect.fromLTRB(10, 10, 30, 30);
      const target = Rect.fromLTRB(28, 28, 32, 32);
      expect(BrushUtil.matchesRect(target, selection, BrushHitStrategy.center), false);
      expect(BrushUtil.matchesRange(28, 32, 10, 30, BrushHitStrategy.center), true);
    });
  });

  group('Shared interaction helpers', () {
    test('合并可选脏区边界并限制浮层坐标不越界', () {
      const a = Rect.fromLTRB(0, 0, 10, 10);
      const b = Rect.fromLTRB(5, 5, 20, 25);
      expect(InteractionUtil.unionDirtyBounds(null, b), b);
      expect(InteractionUtil.unionDirtyBounds(a, null), a);
      expect(InteractionUtil.unionDirtyBounds(a, b), const Rect.fromLTRB(0, 0, 20, 25));

      final clamped = InteractionUtil.clampOffsetToSize(
        const Offset(95, -10),
        parentSize: const Size(100, 80),
        childSize: const Size(30, 20),
      );
      expect(clamped, const Offset(70, 0));
    });

    test('hitElementsByView 支持闭区间边缘命中与默认开区间一致', () {
      final element = _FakeElement();
      final view = _FakeMarkView(
        globalBox: const Rect.fromLTWH(10, 20, 100, 80),
        elements: [element],
      );
      expect(InteractionUtil.hitElementsByView([view], const Offset(110, 100)), isEmpty);
      expect(InteractionUtil.hitElementsByView([view], const Offset(110, 100), inclusive: true), {
        view: [element],
      });
    });

    test('ViewportStateStore 记录首次快照并支持更新 appliedMaxZoom', () {
      final coord = GridCoordView(_FakeContext(), Cartesian());
      final vp = FiniteViewport(viewSize: 100, maxZoom: 2);
      final store = ViewportStateStore();

      final first = store.recordOnce(coord, AxisDim.x, vp, appliedMaxZoom: 5);
      expect(first.maxZoom, 2);
      expect(first.appliedMaxZoom, 5);

      vp.setMaxZoom(5);
      store.recordAppliedMaxZoom(coord, AxisDim.x, vp, 8);
      final updated = store.get(coord, AxisDim.x)!;
      expect(updated.maxZoom, 2);
      expect(updated.appliedMaxZoom, 8);
    });
  });
}

final class _FakeContext extends Fake implements Context {}

final class _FakeElement extends Fake implements Element {}

final class _FakeMarkView extends Fake implements MarkView {
  @override
  bool get isInteractive => true;

  @override
  bool get hasSize => true;

  @override
  final Rect globalBox;

  final List<Element> elements;
  List<Rect>? repainted;

  _FakeMarkView({required this.globalBox, required this.elements});

  @override
  Offset globalToLocal(Offset point, {required bool includeScroll}) => point - globalBox.topLeft;

  @override
  Offset localToGlobal(Offset point, {required bool includeScroll}) => point + globalBox.topLeft;

  @override
  List<Element> hitTestElements(Offset localPosition) => elements;

  @override
  List<Element> getAllElements() => elements;

  @override
  void repaint({List<Rect>? dirty}) {
    repainted = dirty;
  }
}
