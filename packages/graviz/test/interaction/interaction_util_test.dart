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
