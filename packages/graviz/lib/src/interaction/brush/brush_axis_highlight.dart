import 'dart:ui';

import 'package:graviz/graviz.dart';

class BrushAxisHighlightInteraction extends AbstractBrushInteraction {
  /// 用于联动框选结果，例如当某个被选中后，其对应系列的其它 Element
  /// 也应该被选中时，使用该函数返回其它应该执行状态更改的元素。
  final List<Element> Function(Context context, CoordView coord)? siblingElementsOf;
  final bool reverse;
  final double axisHitSlop;

  BrushMode? _controllerMode;
  Rect? _controllerExtent;
  CoordView? _axisControllerCoord;
  _AxisHit? _activeAxisHit;
  CoordView? _highlightedCoord;
  final Map<MarkView, _AxisBrushViewCache> _trackedViews = Map<MarkView, _AxisBrushViewCache>.identity();

  BrushAxisHighlightInteraction({
    required super.brush,
    super.extentGetter,
    this.siblingElementsOf,
    this.reverse = false,
    this.axisHitSlop = 8,
    super.enable,
    super.events,
  });

  @override
  bool hitTest(Context c, Offset globalOffset) {
    if (!enable || isDisposed) {
      return false;
    }
    if (brush.removeOnTapOutside && (controller?.hasBrush ?? false)) {
      return true;
    }
    return _findAxisHit(c, globalOffset) != null;
  }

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
  BrushController ensureController(CoordView coord, Context context) {
    final axisHit = _activeAxisHit;
    final mode = axisHit == null ? brush.mode : _brushModeOf(axisHit.axis.axisDim);
    final extent = axisHit?.hotZone ?? extentGetter?.call(coord) ?? coord.windowBox.shift(coord.globalOffset);

    final current = controller;
    if (current != null &&
        identical(_axisControllerCoord, coord) &&
        _controllerMode == mode &&
        _controllerExtent == extent) {
      return current;
    }

    if (current != null) {
      final currentCoord = _axisControllerCoord ?? this.coord;
      if (current.hasBrush && currentCoord != null) {
        _clearHighlight(context, currentCoord);
      }
      current.dispose();
      controller = null;
    }

    final created = BrushController(
      extent: extent,
      mode: mode,
      hitTester: BrushHitTester(enabledHandles: BrushUtil.effectiveHandlesForMode(mode, brush.selectedHandles)),
      minWidth: brush.minWidth,
      minHeight: brush.minHeight,
      stateCallback: (_) {},
    );
    controller = created;
    _axisControllerCoord = coord;
    _controllerMode = mode;
    _controllerExtent = extent;
    return created;
  }

  @override
  void didUpdateBrush(Context c, CoordView coord, Rect rect) {
    _applyHighlight(c, coord, rect);
  }

  @override
  void didEndBrush(Context c, CoordView coord, Rect rect) {
    _applyHighlight(c, coord, rect);
  }

  @override
  void didSyncBrush(Context c, CoordView coord, Rect rect) {
    _applyHighlight(c, coord, rect);
  }

  @override
  void didCancelBrush(Context c, CoordView coord) {
    _clearHighlight(c, coord);
    _activeAxisHit = null;
  }

  @override
  void didRemoveBrush(Context? c, CoordView? coord, bool emit) {
    if (coord != null) {
      _clearHighlight(c, coord);
    }
    _activeAxisHit = null;
  }

  @override
  void willDisposeBrush(CoordView? coord) {
    if (coord != null) {
      _clearHighlight(null, coord);
    }
  }

  void _applyHighlight(Context c, CoordView coord, Rect brushRect) {
    final dirty = <MarkView, List<Rect>>{};
    final axisDim = _activeAxisHit?.axis.axisDim ?? _axisDimOf(brush.mode);
    final siblingElements = siblingElementsOf?.call(c, coord) ?? const <Element>[];
    final activeElements = siblingElements.isNotEmpty ? Set<Element>.identity() : null;

    if (!identical(_highlightedCoord, coord)) {
      if (_highlightedCoord != null) {
        _clearCoordElements(_highlightedCoord!, dirty);
      }
      _trackedViews.clear();
      _highlightedCoord = coord;
    }

    final views = markViewsOfCoord(coord);
    final seenViews = Set<MarkView>.identity();
    for (final view in views) {
      seenViews.add(view);
      final revision = view.elementStore.revision;
      final cached = _trackedViews[view];
      final queryRect = _axisQueryRect(view, brushRect, axisDim);

      if (cached != null && cached.storeRevision == revision && cached.axisDim == axisDim) {
        final nextRawMatched = Set<Element>.identity();
        if (!queryRect.isEmpty) {
          for (final element in view.elementStore.search(queryRect)) {
            if (_isEmptyElement(element)) {
              continue;
            }
            if (_matches(view, element.boundary.asRect, brushRect, axisDim)) {
              nextRawMatched.add(element);
              if (!cached.rawMatched.contains(element)) {
                _applyState(dirty, view, element, reverse ? stateApplier.setInactive : stateApplier.setActive);
              }
            }
          }
        }
        for (final prev in cached.rawMatched) {
          if (!nextRawMatched.contains(prev)) {
            if (_isEmptyElement(prev)) {
              _applyState(dirty, view, prev, stateApplier.clear);
            } else {
              _applyState(dirty, view, prev, reverse ? stateApplier.setActive : stateApplier.setInactive);
            }
          }
        }
        cached.rawMatched = nextRawMatched;
        if (activeElements != null) {
          if (!reverse) {
            activeElements.addAll(nextRawMatched);
          } else {
            for (final element in view.getAllElements()) {
              if (!_isEmptyElement(element) && !nextRawMatched.contains(element)) {
                activeElements.add(element);
              }
            }
          }
        }
        continue;
      }

      final nextRawMatched = Set<Element>.identity();
      for (final element in view.getAllElements()) {
        if (_isEmptyElement(element)) {
          _applyState(dirty, view, element, stateApplier.clear);
          continue;
        }
        final rawMatched = _matches(view, element.boundary.asRect, brushRect, axisDim);
        if (rawMatched) {
          nextRawMatched.add(element);
        }
        final active = reverse ? !rawMatched : rawMatched;
        if (active) {
          _applyState(dirty, view, element, stateApplier.setActive);
          activeElements?.add(element);
        } else {
          _applyState(dirty, view, element, stateApplier.setInactive);
        }
      }
      _trackedViews[view] = _AxisBrushViewCache(
        storeRevision: revision,
        axisDim: axisDim,
        rawMatched: nextRawMatched,
      );
    }
    _trackedViews.removeWhere((view, _) => !seenViews.contains(view));

    if (siblingElements.isNotEmpty) {
      final markViewMap = c.viewManager.markViewMap;
      Map<Element, MarkView>? fallbackViewOf;
      for (final element in siblingElements) {
        final view = element is MarkElement
            ? markViewMap[element.mark]
            : (fallbackViewOf ??= InteractionUtil.elementViewMap(markViewMap.values))[element];
        if (activeElements!.contains(element)) {
          _applyState(dirty, view, element, stateApplier.setActive);
        } else {
          _applyState(dirty, view, element, stateApplier.setInactive);
        }
      }
    }
    InteractionUtil.repaintDirty(dirty);
  }

  Rect _axisQueryRect(MarkView view, Rect brushRect, AxisDim? axisDim) {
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

  bool _matches(MarkView view, Rect rect, Rect brushRect, AxisDim? axisDim) {
    final globalRect = InteractionUtil.localRectToGlobal(view, rect);
    if (axisDim == AxisDim.x) {
      return globalRect.right >= brushRect.left && globalRect.left <= brushRect.right;
    }
    if (axisDim == AxisDim.y) {
      return globalRect.bottom >= brushRect.top && globalRect.top <= brushRect.bottom;
    }
    return globalRect.right >= brushRect.left &&
        globalRect.left <= brushRect.right &&
        globalRect.bottom >= brushRect.top &&
        globalRect.top <= brushRect.bottom;
  }

  void _clearHighlight(Context? c, CoordView coord) {
    final dirty = <MarkView, List<Rect>>{};
    final siblingElements = c == null ? const <Element>[] : siblingElementsOf?.call(c, coord) ?? const <Element>[];
    _clearCoordElements(coord, dirty);
    if (siblingElements.isNotEmpty && c != null) {
      final markViewMap = c.viewManager.markViewMap;
      Map<Element, MarkView>? fallbackViewOf;
      for (final element in siblingElements) {
        final view = element is MarkElement
            ? markViewMap[element.mark]
            : (fallbackViewOf ??= InteractionUtil.elementViewMap(markViewMap.values))[element];
        _applyState(dirty, view, element, stateApplier.clear);
      }
    }
    InteractionUtil.repaintDirty(dirty);
  }

  void _clearCoordElements(CoordView coord, Map<MarkView, List<Rect>> dirty) {
    _trackedViews.clear();
    _highlightedCoord = null;
    for (final view in markViewsOfCoord(coord)) {
      for (final element in view.getAllElements()) {
        _applyState(dirty, view, element, stateApplier.clear);
      }
    }
  }

  bool _isEmptyElement(Element element) {
    return element is MarkElement && element.shape is EmptyShape;
  }

  void _applyState(
    Map<MarkView, List<Rect>> dirty,
    MarkView? view,
    Element element,
    bool Function(Element element) apply,
  ) {
    if (view == null) {
      return;
    }
    final dirtyRect = stateApplier.applyState(element, apply);
    if (dirtyRect == null) {
      return;
    }
    dirty.putIfAbsent(view, () => <Rect>[]).add(dirtyRect);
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

  BrushMode _brushModeOf(AxisDim dim) {
    if (dim == AxisDim.x) {
      return BrushMode.x;
    }
    if (dim == AxisDim.y) {
      return BrushMode.y;
    }
    return brush.mode;
  }

  AxisDim? _axisDimOf(BrushMode mode) {
    if (mode == BrushMode.x) {
      return AxisDim.x;
    }
    if (mode == BrushMode.y) {
      return AxisDim.y;
    }
    return null;
  }
}

final class _AxisBrushViewCache {
  final int storeRevision;
  final AxisDim? axisDim;
  Set<Element> rawMatched;

  _AxisBrushViewCache({required this.storeRevision, required this.axisDim, required this.rawMatched});
}

final class _AxisHit {
  final CoordView coord;
  final AxisView axis;
  final Rect hotZone;

  const _AxisHit({required this.coord, required this.axis, required this.hotZone});
}
