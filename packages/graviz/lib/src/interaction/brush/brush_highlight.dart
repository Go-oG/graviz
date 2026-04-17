import 'dart:ui';

import 'package:graviz/graviz.dart';

class BrushHighlightInteraction extends AbstractBrushInteraction {
  ///用于联动框选结果，例如当某个被选中后，其对应系列的其它Element也应该被选中时
  ///使用该函数返回其它应该执行状态更改的
  final Fun3<Context, CoordView, List<Element>>? siblingElementsOf;

  CoordView? _highlightedCoord;
  final Map<MarkView, _BrushViewCache> _trackedViews = Map<MarkView, _BrushViewCache>.identity();

  BrushHighlightInteraction({
    required super.brush,
    super.extentGetter,
    this.siblingElementsOf,
    super.enable,
    super.events,
  });

  @override
  void didUpdateBrush(c, coord, rect) {
    _applyHighlight(c, coord, rect);
  }

  @override
  void didEndBrush(c, coord, Rect rect) {
    _applyHighlight(c, coord, rect);
  }

  @override
  void didSyncBrush(Context c, CoordView coord, Rect rect) {
    _applyHighlight(c, coord, rect);
  }

  @override
  void didCancelBrush(Context c, CoordView coord) {
    _clearHighlight(c, coord);
  }

  @override
  void didRemoveBrush(Context? c, CoordView? coord, bool emit) {
    if (c == null || coord == null) {
      _clearHighlightWithoutContext(coord);
      return;
    }
    _clearHighlight(c, coord);
  }

  @override
  void willDisposeBrush(CoordView? coord) {
    _clearHighlightWithoutContext(coord);
  }

  void _applyHighlight(Context c, CoordView coord, Rect brushRect) {
    final dirty = <MarkView, List<Rect>>{};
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
      final localBrushRect = InteractionUtil.globalRectToLocal(view, brushRect);
      final revision = view.elementStore.revision;
      final cached = _trackedViews[view];

      if (cached != null && cached.storeRevision == revision) {
        // 增量路径：通过空间索引只处理新进入和退出框选区域的元素，避免每帧 O(N) 全表扫描
        final nextActive = Set<Element>.identity();
        if (!localBrushRect.isEmpty) {
          final candidates = view.elementStore.search(localBrushRect.inflate(1e-3));
          for (final element in candidates) {
            final rect = element.boundary.asRect;
            if (rect.isEmpty) {
              continue;
            }
            if (_matches(rect, localBrushRect)) {
              nextActive.add(element);
              if (!cached.activeElements.contains(element)) {
                _applyState(dirty, view, element, stateApplier.setActive);
              }
            }
          }
        }
        for (final prev in cached.activeElements) {
          if (!nextActive.contains(prev)) {
            final rect = prev.boundary.asRect;
            _applyState(dirty, view, prev, rect.isEmpty ? stateApplier.clear : stateApplier.setInactive);
          }
        }
        cached.activeElements = nextActive;
        activeElements?.addAll(nextActive);
        continue;
      }

      // 首次进入或元素集合变化时执行全量初始化，把未命中元素置为 inactive
      final nextActive = Set<Element>.identity();
      for (final element in view.getAllElements()) {
        final rect = element.boundary.asRect;
        if (rect.isEmpty) {
          _applyState(dirty, view, element, stateApplier.clear);
          continue;
        }
        if (_matches(rect, localBrushRect)) {
          _applyState(dirty, view, element, stateApplier.setActive);
          nextActive.add(element);
        } else {
          _applyState(dirty, view, element, stateApplier.setInactive);
        }
      }
      _trackedViews[view] = _BrushViewCache(storeRevision: revision, activeElements: nextActive);
      activeElements?.addAll(nextActive);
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

  bool _matches(Rect elementRect, Rect brushRect) {
    switch (brush.strategy) {
      case BrushHitStrategy.intersect:
        return elementRect.overlaps(brushRect);
      case BrushHitStrategy.contain:
        return elementRect.left >= brushRect.left &&
            elementRect.right <= brushRect.right &&
            elementRect.top >= brushRect.top &&
            elementRect.bottom <= brushRect.bottom;
      case BrushHitStrategy.center:
        return brushRect.contains(elementRect.center);
    }
  }

  void _clearHighlight(Context c, CoordView coord) {
    final dirty = <MarkView, List<Rect>>{};
    final siblingElements = siblingElementsOf?.call(c, coord) ?? const <Element>[];

    _clearCoordElements(coord, dirty);
    if (siblingElements.isNotEmpty) {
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

  void _clearHighlightWithoutContext(CoordView? coord) {
    if (coord == null) return;

    final dirty = <MarkView, List<Rect>>{};
    _clearCoordElements(coord, dirty);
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
}

class BrushXHighlight extends BrushHighlightInteraction {
  BrushXHighlight({
    Brush? brush,
    super.extentGetter,
    super.siblingElementsOf,
    super.enable,
    super.events = const [TriggerEvent.drag, TriggerEvent.tap],
  }) : super(brush: brush ?? const Brush(mode: BrushMode.x));
}

class BrushYHighlight extends BrushHighlightInteraction {
  BrushYHighlight({
    Brush? brush,
    super.extentGetter,
    super.siblingElementsOf,
    super.enable,
    super.events = const [TriggerEvent.drag, TriggerEvent.tap],
  }) : super(brush: brush ?? const Brush(mode: BrushMode.y));
}

final class _BrushViewCache {
  final int storeRevision;
  Set<Element> activeElements;

  _BrushViewCache({required this.storeRevision, required this.activeElements});
}
