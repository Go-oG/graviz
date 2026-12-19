import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

/// 刷选元素状态应用器（保留为 [ElementStateApplier] 的语义别名）。
class BrushStateApplier extends ElementStateApplier {
  const BrushStateApplier();
}

class DomainRangeSelection {
  final NormalizedRange domainX;
  final NormalizedRange domainY;

  const DomainRangeSelection({required this.domainX, required this.domainY});
}

class BrushSelectionMapper {
  const BrushSelectionMapper();

  DomainRangeSelection selectionOf(Context context, CoordView coord, Rect globalRect, {MarkView? view}) {
    final local = InteractionUtil.globalRectToPlotLocal(coord, globalRect);
    // 每个图层可能绑定独立轴。normalizeOf 会逆转转置、连续视觉 Y 轴和自定义变换。
    final bindings = view?.xBinding != null && view?.yBinding != null
        ? (view!.xBinding!, view.yBinding!)
        : InteractionUtil.resolveAxisBindings(coord.axisViewMap.values, markViews: coord.markViews);
    if (bindings != null) {
      final p0 = coord.normalizeOf(bindings.$1, local.left, bindings.$2, local.top, includeScroll: true);
      final p1 = coord.normalizeOf(bindings.$1, local.right, bindings.$2, local.bottom, includeScroll: true);
      return DomainRangeSelection(
        domainX: NormalizedRange.of(math.min(p0.dx.value, p1.dx.value), math.max(p0.dx.value, p1.dx.value)),
        domainY: NormalizedRange.of(math.min(p0.dy.value, p1.dy.value), math.max(p0.dy.value, p1.dy.value)),
      );
    }

    final xViewPort = coord.xViewPort;
    final yViewPort = coord.yViewPort;
    final x0 = xViewPort.normalizeOf(local.left, includeScroll: true);
    final x1 = xViewPort.normalizeOf(local.right, includeScroll: true);
    final y0 = yViewPort.normalizeOf(local.bottom, includeScroll: true);
    final y1 = yViewPort.normalizeOf(local.top, includeScroll: true);

    final visualX = NormalizedRange.of(math.min(x0, x1), math.max(x0, x1));
    final visualY = NormalizedRange.of(math.min(y0, y1), math.max(y0, y1));
    return DomainRangeSelection(
      domainX: coord.visualAxisOf(AxisDim.x).isX ? visualX : visualY,
      domainY: coord.visualAxisOf(AxisDim.y) == AxisDim.y ? visualY : visualX,
    );
  }

  Rect pixelsOf(Context context, CoordView coord, DomainRangeSelection selection) {
    final bindings = InteractionUtil.resolveAxisBindings(coord.axisViewMap.values, markViews: coord.markViews);
    if (bindings != null) {
      final c0 = coord.pixelPosOf(bindings.$1, selection.domainX.start, bindings.$2, selection.domainY.start);
      final c1 = coord.pixelPosOf(bindings.$1, selection.domainX.end, bindings.$2, selection.domainY.end);
      final v0 = coord.contentToView(c0);
      final v1 = coord.contentToView(c1);
      return InteractionUtil.plotLocalRectToGlobal(coord, Rect.fromPoints(v0, v1));
    }

    final xVp = coord.dataViewportOf(AxisDim.x);
    final yVp = coord.dataViewportOf(AxisDim.y);
    final x0 = xVp.contentToView(xVp.pixelOf(selection.domainX.start));
    final x1 = xVp.contentToView(xVp.pixelOf(selection.domainX.end));
    final y0 = yVp.contentToView(yVp.pixelOf(selection.domainY.start));
    final y1 = yVp.contentToView(yVp.pixelOf(selection.domainY.end));
    final xIsVisualX = coord.visualAxisOf(AxisDim.x).isX;
    final vx0 = xIsVisualX ? x0 : y0;
    final vx1 = xIsVisualX ? x1 : y1;
    final vy0 = xIsVisualX ? y0 : x0;
    final vy1 = xIsVisualX ? y1 : x1;
    final local = BrushUtil.normalizeRect(Rect.fromLTRB(vx0, vy0, vx1, vy1));
    return InteractionUtil.plotLocalRectToGlobal(coord, local);
  }
}

class BrushHitTester {
  final double handleSize;
  final Set<BrushHitPart> enabledHandles;

  const BrushHitTester({this.handleSize = 24, required this.enabledHandles});

  BrushHitTestResult hitTest(Rect? rect, Offset point) {
    if (rect == null) return const BrushHitTestResult(BrushHitPart.none);
    final s = handleSize;
    final half = s / 2;

    // 优先判定角控制柄，避免小选区时被边控制柄吞噬
    for (final corner in [
      (BrushHitPart.topLeft, rect.left, rect.top),
      (BrushHitPart.topRight, rect.right, rect.top),
      (BrushHitPart.bottomRight, rect.right, rect.bottom),
      (BrushHitPart.bottomLeft, rect.left, rect.bottom),
    ]) {
      if (!enabledHandles.contains(corner.$1)) continue;
      final box = Rect.fromLTWH(corner.$2 - half, corner.$3 - half, s, s);
      if (box.contains(point)) return BrushHitTestResult(corner.$1, handleRect: box);
    }

    // 边控制柄：未启用相邻角点时延伸至整条边，且小选区时收缩内缩量避免退化为 0 宽/高
    final hInset = math.min(half, rect.width / 4);
    final vInset = math.min(half, rect.height / 4);

    for (final edge in [
      (BrushHitPart.top, BrushHitPart.topLeft, BrushHitPart.topRight, rect.top),
      (BrushHitPart.bottom, BrushHitPart.bottomLeft, BrushHitPart.bottomRight, rect.bottom),
    ]) {
      if (!enabledHandles.contains(edge.$1)) continue;
      final left = enabledHandles.contains(edge.$2) ? rect.left + hInset : rect.left;
      final right = enabledHandles.contains(edge.$3) ? rect.right - hInset : rect.right;
      if (right > left) {
        final box = Rect.fromLTRB(left, edge.$4 - half, right, edge.$4 + half);
        if (box.contains(point)) return BrushHitTestResult(edge.$1, handleRect: box);
      }
    }
    for (final edge in [
      (BrushHitPart.left, BrushHitPart.topLeft, BrushHitPart.bottomLeft, rect.left),
      (BrushHitPart.right, BrushHitPart.topRight, BrushHitPart.bottomRight, rect.right),
    ]) {
      if (!enabledHandles.contains(edge.$1)) continue;
      final top = enabledHandles.contains(edge.$2) ? rect.top + vInset : rect.top;
      final bottom = enabledHandles.contains(edge.$3) ? rect.bottom - vInset : rect.bottom;
      if (bottom > top) {
        final box = Rect.fromLTRB(edge.$4 - half, top, edge.$4 + half, bottom);
        if (box.contains(point)) return BrushHitTestResult(edge.$1, handleRect: box);
      }
    }

    if (enabledHandles.contains(BrushHitPart.selection) && rect.contains(point)) {
      return const BrushHitTestResult(BrushHitPart.selection);
    }

    return const BrushHitTestResult(BrushHitPart.background);
  }
}

class BrushHitTestResult {
  final BrushHitPart part;
  final Rect? handleRect;

  const BrushHitTestResult(this.part, {this.handleRect});

  bool get isNone => part == BrushHitPart.none;

  bool get isSelection => part == BrushHitPart.selection;

  bool get isHandle => part.isHandle;
}
