import 'dart:ui';

import 'package:graviz/graviz.dart';

class BrushAxisHighlightInteraction extends AbstractBrushHighlightInteraction {
  final bool reverse;
  final double axisHitSlop;

  _AxisHit? _activeAxisHit;

  BrushAxisHighlightInteraction({
    required super.brush,
    super.siblingElementsOf,
    this.reverse = false,
    this.axisHitSlop = 8,
    super.extentGetter,
    super.onBrushStart,
    super.onBrushUpdate,
    super.onBrushEnd,
    super.onBrushRemove,
    super.enable,
    super.events,
  });

  @override
  bool get reverseHighlight => reverse;

  @override
  bool hasHitTarget(Context c, Offset globalOffset) => _findAxisHit(c, globalOffset) != null;

  @override
  CoordView? findPrimaryCoord(Context c, Offset globalOffset) {
    final hit = _findAxisHit(c, globalOffset);
    if (hit == null) {
      return null;
    }
    _activeAxisHit = hit;
    return hit.coord;
  }

  @override
  BrushMode resolveBrushMode(CoordView coord) {
    final axisHit = _activeAxisHit;
    return axisHit == null ? brush.mode : _brushModeOf(axisHit.axis.axisDim);
  }

  @override
  Rect resolveExtent(CoordView coord) => _activeAxisHit?.hotZone ?? super.resolveExtent(coord);

  @override
  void onBeforeRecreateController(Context context, CoordView? previousCoord, BrushController current) {
    if (current.hasBrush && previousCoord != null) {
      clearHighlight(context, previousCoord);
    }
  }

  @override
  void didCancelBrush(Context c, CoordView coord) {
    super.didCancelBrush(c, coord);
    _activeAxisHit = null;
  }

  @override
  void didRemoveBrush(Context? c, CoordView? coord, bool emit) {
    super.didRemoveBrush(c, coord, emit);
    _activeAxisHit = null;
  }

  @override
  Object? cacheTokenOf(CoordView coord) => _activeAxisHit?.axis.axisDim ?? _axisDimOf(brush.mode);

  @override
  bool isEmptyElement(Element element) => element is MarkElement && element.shape is EmptyShape;

  @override
  Rect queryRectOf(MarkView view, Rect brushRect, Object? token) {
    final axisDim = token as AxisDim?;
    final localRect = InteractionUtil.globalRectToLocal(view, brushRect);
    final contentBounds = view.coord.paintBoundary?.asRect ?? view.visibleContentBox;
    if (axisDim == AxisDim.x) {
      final top = contentBounds.top < localRect.top ? contentBounds.top : localRect.top;
      final bottom = contentBounds.bottom > localRect.bottom ? contentBounds.bottom : localRect.bottom;
      return Rect.fromLTRB(localRect.left - 1e-3, top - 1e-3, localRect.right + 1e-3, bottom + 1e-3);
    }
    if (axisDim == AxisDim.y) {
      final left = contentBounds.left < localRect.left ? contentBounds.left : localRect.left;
      final right = contentBounds.right > localRect.right ? contentBounds.right : localRect.right;
      return Rect.fromLTRB(left - 1e-3, localRect.top - 1e-3, right + 1e-3, localRect.bottom + 1e-3);
    }
    return localRect.inflate(1e-3);
  }

  @override
  bool matchesElement(MarkView view, Element element, Rect brushRect, Object? token) {
    final axisDim = token as AxisDim?;
    final globalRect = InteractionUtil.localRectToGlobal(view, element.boundary.asRect);
    if (axisDim == AxisDim.x) {
      return BrushUtil.matchesRange(
        globalRect.left,
        globalRect.right,
        brushRect.left,
        brushRect.right,
        BrushHitStrategy.intersect,
      );
    }
    if (axisDim == AxisDim.y) {
      return BrushUtil.matchesRange(
        globalRect.top,
        globalRect.bottom,
        brushRect.top,
        brushRect.bottom,
        BrushHitStrategy.intersect,
      );
    }
    return globalRect.right >= brushRect.left &&
        globalRect.left <= brushRect.right &&
        globalRect.bottom >= brushRect.top &&
        globalRect.top <= brushRect.bottom;
  }

  _AxisHit? _findAxisHit(Context c, Offset globalOffset) {
    for (final coord in c.viewManager.coordViews) {
      if (!coord.isInteractive || !coord.hasSize) continue;
      for (final axis in coord.axisViewList) {
        if (!axis.hasSize) continue;
        final hotZone = _hotZoneOf(axis);
        if (hotZone.contains(globalOffset)) {
          return _AxisHit(coord: coord, axis: axis, hotZone: hotZone);
        }
      }
    }
    return null;
  }

  Rect _hotZoneOf(AxisView axis) {
    final rect = axis.globalBox;
    if (axis.axisDim == AxisDim.x) {
      return Rect.fromLTRB(rect.left, rect.top - axisHitSlop, rect.right, rect.bottom + axisHitSlop);
    }
    if (axis.axisDim == AxisDim.y) {
      return Rect.fromLTRB(rect.left - axisHitSlop, rect.top, rect.right + axisHitSlop, rect.bottom);
    }
    return rect.inflate(axisHitSlop);
  }

  BrushMode _brushModeOf(AxisDim dim) => switch (dim) {
    AxisDim.x => BrushMode.x,
    AxisDim.y => BrushMode.y,
  };

  AxisDim? _axisDimOf(BrushMode mode) => switch (mode) {
    BrushMode.x => AxisDim.x,
    BrushMode.y => AxisDim.y,
    BrushMode.xy => null,
  };
}

final class _AxisHit {
  final CoordView coord;
  final AxisView axis;
  final Rect hotZone;

  const _AxisHit({required this.coord, required this.axis, required this.hotZone});
}
