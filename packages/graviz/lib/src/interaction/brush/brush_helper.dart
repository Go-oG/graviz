import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

class BrushStateApplier {
  BrushStateApplier();

  bool clear(Element element) {
    return element.removeStates(const [NodeState.active, NodeState.inactive]);
  }

  bool setActive(Element element) {
    return element.addAndRemoveState(NodeState.active, NodeState.inactive);
  }

  bool setInactive(Element element) {
    return element.addAndRemoveState(NodeState.inactive, NodeState.active);
  }

  /// 应用元素状态并返回状态变化覆盖的脏区（包含描边、阴影和标签范围）
  Rect? applyState(Element element, bool Function(Element element) apply) {
    final oldBounds = _boundsOf(element);
    if (!apply(element)) {
      return null;
    }
    final nextBounds = _boundsOf(element);
    if (oldBounds == null) {
      return nextBounds;
    }
    if (nextBounds == null) {
      return oldBounds;
    }
    return oldBounds.expandToInclude(nextBounds);
  }

  Rect? _boundsOf(Element element) {
    if (element is MarkElement) {
      if (element.shape is EmptyShape) {
        return null;
      }
      return element.paintBounds;
    }
    return element.boundary.asRect;
  }
}

class DomainRangeSelection {
  final NormalizedRange domainX;
  final NormalizedRange domainY;

  const DomainRangeSelection({required this.domainX, required this.domainY});
}

class BrushSelectionMapper {
  const BrushSelectionMapper();

  DomainRangeSelection selectionOf(Context context, CoordView coord, Rect globalRect) {
    final local = globalRect.shift(-coord.globalOffset - coord.windowBox.topLeft);
    final bindings = _resolveAxisBindings(coord);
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
    final bindings = _resolveAxisBindings(coord);
    if (bindings != null) {
      final c0 = coord.pixelPosOf(bindings.$1, selection.domainX.start, bindings.$2, selection.domainY.start);
      final c1 = coord.pixelPosOf(bindings.$1, selection.domainX.end, bindings.$2, selection.domainY.end);
      final v0 = coord.contentToView(c0);
      final v1 = coord.contentToView(c1);
      final local = Rect.fromPoints(v0, v1);
      return local.shift(coord.windowBox.topLeft + coord.globalOffset);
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
    final local = Rect.fromLTRB(
      math.min(vx0, vx1),
      math.min(vy0, vy1),
      math.max(vx0, vx1),
      math.max(vy0, vy1),
    );
    return local.shift(coord.windowBox.topLeft + coord.globalOffset);
  }

  (ScaleBinding, ScaleBinding)? _resolveAxisBindings(CoordView coord) {
    ScaleBinding? xBinding;
    ScaleBinding? yBinding;
    for (final axis in coord.axisViewMap.values) {
      final binding = axis.scaleBinding;
      if (binding.isXPos) {
        xBinding ??= binding;
      } else {
        yBinding ??= binding;
      }
      if (xBinding != null && yBinding != null) {
        return (xBinding, yBinding);
      }
    }
    for (final view in coord.markViews) {
      xBinding ??= view.xBinding;
      yBinding ??= view.yBinding;
      if (xBinding != null && yBinding != null) {
        return (xBinding, yBinding);
      }
    }
    if (xBinding == null && yBinding == null) {
      return null;
    }
    final mark = xBinding?.mark ?? yBinding!.mark;
    return (
      xBinding ?? ScaleBinding(mark: mark, encoder: const NoneEncoder(dim: Dim.x)),
      yBinding ?? ScaleBinding(mark: mark, encoder: const NoneEncoder(dim: Dim.y)),
    );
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
    if (enabledHandles.contains(BrushHitPart.topLeft)) {
      final box = Rect.fromLTWH(rect.left - half, rect.top - half, s, s);
      if (box.contains(point)) return BrushHitTestResult(BrushHitPart.topLeft, handleRect: box);
    }
    if (enabledHandles.contains(BrushHitPart.topRight)) {
      final box = Rect.fromLTWH(rect.right - half, rect.top - half, s, s);
      if (box.contains(point)) return BrushHitTestResult(BrushHitPart.topRight, handleRect: box);
    }
    if (enabledHandles.contains(BrushHitPart.bottomRight)) {
      final box = Rect.fromLTWH(rect.right - half, rect.bottom - half, s, s);
      if (box.contains(point)) return BrushHitTestResult(BrushHitPart.bottomRight, handleRect: box);
    }
    if (enabledHandles.contains(BrushHitPart.bottomLeft)) {
      final box = Rect.fromLTWH(rect.left - half, rect.bottom - half, s, s);
      if (box.contains(point)) return BrushHitTestResult(BrushHitPart.bottomLeft, handleRect: box);
    }

    // 边控制柄：未启用相邻角点时延伸至整条边，且小选区时收缩内缩量避免退化为 0 宽/高
    final hInset = math.min(half, rect.width / 4);
    final vInset = math.min(half, rect.height / 4);

    if (enabledHandles.contains(BrushHitPart.top)) {
      final left = enabledHandles.contains(BrushHitPart.topLeft) ? rect.left + hInset : rect.left;
      final right = enabledHandles.contains(BrushHitPart.topRight) ? rect.right - hInset : rect.right;
      if (right > left) {
        final box = Rect.fromLTRB(left, rect.top - half, right, rect.top + half);
        if (box.contains(point)) return BrushHitTestResult(BrushHitPart.top, handleRect: box);
      }
    }
    if (enabledHandles.contains(BrushHitPart.bottom)) {
      final left = enabledHandles.contains(BrushHitPart.bottomLeft) ? rect.left + hInset : rect.left;
      final right = enabledHandles.contains(BrushHitPart.bottomRight) ? rect.right - hInset : rect.right;
      if (right > left) {
        final box = Rect.fromLTRB(left, rect.bottom - half, right, rect.bottom + half);
        if (box.contains(point)) return BrushHitTestResult(BrushHitPart.bottom, handleRect: box);
      }
    }
    if (enabledHandles.contains(BrushHitPart.left)) {
      final top = enabledHandles.contains(BrushHitPart.topLeft) ? rect.top + vInset : rect.top;
      final bottom = enabledHandles.contains(BrushHitPart.bottomLeft) ? rect.bottom - vInset : rect.bottom;
      if (bottom > top) {
        final box = Rect.fromLTRB(rect.left - half, top, rect.left + half, bottom);
        if (box.contains(point)) return BrushHitTestResult(BrushHitPart.left, handleRect: box);
      }
    }
    if (enabledHandles.contains(BrushHitPart.right)) {
      final top = enabledHandles.contains(BrushHitPart.topRight) ? rect.top + vInset : rect.top;
      final bottom = enabledHandles.contains(BrushHitPart.bottomRight) ? rect.bottom - vInset : rect.bottom;
      if (bottom > top) {
        final box = Rect.fromLTRB(rect.right - half, top, rect.right + half, bottom);
        if (box.contains(point)) return BrushHitTestResult(BrushHitPart.right, handleRect: box);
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
