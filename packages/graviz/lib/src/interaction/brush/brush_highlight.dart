import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

/// 刷选高亮类交互的公共基类，统一封装：
/// - 基于 `elementStore.revision` + 空间索引的增量/全量双路径高亮；
/// - 跨坐标系切换时的旧高亮清理；
/// - `siblingElementsOf` 联动元素状态同步与脏区局部重绘。
abstract class AbstractBrushHighlightInteraction extends AbstractBrushInteraction {
  /// 用于联动框选结果，例如当某个被选中后，其对应系列的其它 Element
  /// 也应该被选中时，使用该函数返回其它应该执行状态更改的元素。
  final List<Element> Function(Context context, CoordView coord)? siblingElementsOf;

  CoordView? _highlightedCoord;
  final Map<MarkView, _BrushHighlightViewCache> _trackedViews = Map<MarkView, _BrushHighlightViewCache>.identity();

  AbstractBrushHighlightInteraction({
    required super.brush,
    this.siblingElementsOf,
    super.extentGetter,
    super.onBrushStart,
    super.onBrushUpdate,
    super.onBrushEnd,
    super.onBrushRemove,
    super.enable,
    super.events,
  });

  @override
  void didUpdateBrush(Context c, CoordView coord, Rect rect) => applyHighlight(c, coord, rect);

  @override
  void didEndBrush(Context c, CoordView coord, Rect rect) => applyHighlight(c, coord, rect);

  @override
  void didSyncBrush(Context c, CoordView coord, Rect rect) => applyHighlight(c, coord, rect);

  @override
  void didCancelBrush(Context c, CoordView coord) => clearHighlight(c, coord);

  @override
  void didRemoveBrush(Context? c, CoordView? coord, bool emit) {
    if (coord != null) {
      clearHighlight(c, coord);
    }
  }

  @override
  void willDisposeBrush(CoordView? coord) {
    if (coord != null) {
      clearHighlight(null, coord);
    }
  }

  @protected
  bool get reverseHighlight => false;

  @protected
  bool get collectActiveElements => false;

  @protected
  Object? cacheTokenOf(CoordView coord) => null;

  @protected
  Rect queryRectOf(MarkView view, Rect brushRect, Object? token);

  @protected
  bool matchesElement(MarkView view, Element element, Rect brushRect, Object? token);

  @protected
  bool isEmptyElement(Element element) => element.boundary.asRect.isEmpty;

  @protected
  Iterable<MarkView> takeExtraViewsToClear() => const [];

  @protected
  void afterCoordHighlight(
    Context c,
    CoordView coord,
    Rect brushRect,
    Set<Element>? activeElements,
    bool hasSiblings,
    Map<MarkView, List<Rect>> dirty,
  ) {}

  @protected
  void applyHighlight(Context c, CoordView coord, Rect brushRect) {
    final dirty = <MarkView, List<Rect>>{};
    final siblingElements = siblingElementsOf?.call(c, coord) ?? const <Element>[];
    final needActive = collectActiveElements || siblingElements.isNotEmpty;
    final activeElements = needActive ? Set<Element>.identity() : null;
    final token = cacheTokenOf(coord);
    final reversed = reverseHighlight;

    if (!identical(_highlightedCoord, coord)) {
      if (_highlightedCoord != null) {
        _clearCoordElements(_highlightedCoord!, dirty);
      }
      _trackedViews.clear();
      _highlightedCoord = coord;
    }

    final seenViews = Set<MarkView>.identity();
    for (final view in markViewsOfCoord(coord)) {
      seenViews.add(view);
      final revision = view.elementStore.revision;
      final cached = _trackedViews[view];
      final queryRect = queryRectOf(view, brushRect, token);

      if (cached != null && cached.storeRevision == revision && cached.token == token) {
        final nextRawMatched = Set<Element>.identity();
        if (!queryRect.isEmpty) {
          for (final element in view.elementStore.search(queryRect)) {
            if (isEmptyElement(element)) continue;
            if (matchesElement(view, element, brushRect, token)) {
              nextRawMatched.add(element);
              if (!cached.rawMatched.contains(element)) {
                stateApplier.applyToDirty(
                  dirty,
                  view,
                  element,
                  reversed ? stateApplier.setInactive : stateApplier.setActive,
                );
              }
            }
          }
        }
        for (final prev in cached.rawMatched) {
          if (!nextRawMatched.contains(prev)) {
            final apply = isEmptyElement(prev)
                ? stateApplier.clear
                : (reversed ? stateApplier.setActive : stateApplier.setInactive);
            stateApplier.applyToDirty(dirty, view, prev, apply);
          }
        }
        cached.rawMatched = nextRawMatched;
        if (activeElements != null) {
          if (!reversed) {
            activeElements.addAll(nextRawMatched);
          } else {
            for (final element in view.getAllElements()) {
              if (!isEmptyElement(element) && !nextRawMatched.contains(element)) {
                activeElements.add(element);
              }
            }
          }
        }
        continue;
      }

      final nextRawMatched = Set<Element>.identity();
      for (final element in view.getAllElements()) {
        if (isEmptyElement(element)) {
          stateApplier.applyToDirty(dirty, view, element, stateApplier.clear);
          continue;
        }
        final rawMatched = matchesElement(view, element, brushRect, token);
        if (rawMatched) {
          nextRawMatched.add(element);
        }
        final active = reversed ? !rawMatched : rawMatched;
        stateApplier.applyToDirty(dirty, view, element, active ? stateApplier.setActive : stateApplier.setInactive);
        if (active) {
          activeElements?.add(element);
        }
      }
      _trackedViews[view] = _BrushHighlightViewCache(storeRevision: revision, token: token, rawMatched: nextRawMatched);
    }
    _trackedViews.removeWhere((view, _) => !seenViews.contains(view));

    afterCoordHighlight(c, coord, brushRect, activeElements, siblingElements.isNotEmpty, dirty);

    if (siblingElements.isNotEmpty) {
      final resolver = ElementViewResolver(c.viewManager.markViewMap);
      for (final element in siblingElements) {
        final apply = activeElements!.contains(element) ? stateApplier.setActive : stateApplier.setInactive;
        stateApplier.applyToDirty(dirty, resolver.resolve(element), element, apply);
      }
    }
    InteractionUtil.repaintDirty(dirty);
  }

  @protected
  void clearHighlight(Context? c, CoordView coord) {
    final dirty = <MarkView, List<Rect>>{};
    final siblingElements = c == null ? const <Element>[] : siblingElementsOf?.call(c, coord) ?? const <Element>[];
    _clearCoordElements(coord, dirty);
    if (siblingElements.isNotEmpty && c != null) {
      final resolver = ElementViewResolver(c.viewManager.markViewMap);
      for (final element in siblingElements) {
        stateApplier.applyToDirty(dirty, resolver.resolve(element), element, stateApplier.clear);
      }
    }
    InteractionUtil.repaintDirty(dirty);
  }

  void _clearCoordElements(CoordView coord, Map<MarkView, List<Rect>> dirty) {
    _trackedViews.clear();
    _highlightedCoord = null;
    final views = [...takeExtraViewsToClear(), ...markViewsOfCoord(coord)];
    for (final view in views) {
      if (view.isDisposed) continue;
      for (final element in view.getAllElements()) {
        stateApplier.applyToDirty(dirty, view, element, stateApplier.clear);
      }
    }
  }
}

class BrushHighlightInteraction extends AbstractBrushHighlightInteraction {
  /// 将当前选区按数据键联动到所有坐标系。默认使用原始行号。
  final bool linkCoords;
  final Object? Function(Datum datum)? keyOf;
  final _linkedViews = Set<MarkView>.identity();

  BrushHighlightInteraction({
    required super.brush,
    super.extentGetter,
    super.onBrushStart,
    super.onBrushUpdate,
    super.onBrushEnd,
    super.onBrushRemove,
    super.siblingElementsOf,
    this.linkCoords = false,
    this.keyOf,
    super.enable,
    super.events,
  });

  @override
  bool get collectActiveElements => linkCoords;

  @override
  Rect queryRectOf(MarkView view, Rect brushRect, Object? token) {
    final local = InteractionUtil.globalRectToLocal(view, brushRect);
    return local.isEmpty ? Rect.zero : local.inflate(1e-3);
  }

  @override
  bool matchesElement(MarkView view, Element element, Rect brushRect, Object? token) {
    final localBrushRect = InteractionUtil.globalRectToLocal(view, brushRect);
    return matchesRect(element.boundary.asRect, localBrushRect);
  }

  @override
  Iterable<MarkView> takeExtraViewsToClear() {
    if (_linkedViews.isEmpty) return const [];
    final views = _linkedViews.toList(growable: false);
    _linkedViews.clear();
    return views;
  }

  @override
  void afterCoordHighlight(
    Context c,
    CoordView coord,
    Rect brushRect,
    Set<Element>? activeElements,
    bool hasSiblings,
    Map<MarkView, List<Rect>> dirty,
  ) {
    if (!linkCoords || activeElements == null) return;
    Object? key(Datum datum) => keyOf == null ? datum.rowData.index : keyOf!(datum);
    // 源视图复用上面的空间索引命中，避免再扫描一次全部散点。
    final keys = <Object>{};
    for (final element in activeElements) {
      if (element is LeafElement) {
        final value = key(element.datum);
        if (value != null) keys.add(value);
      } else if (element is ElementGroup) {
        final layer = c.viewManager.markViewMap[element.mark];
        if (layer == null) continue;
        for (final leaf in element.elementList) {
          final center = InteractionUtil.leafCenterGlobal(layer, leaf);
          if (center == null || !brushRect.contains(center)) continue;
          final value = key(leaf.datum);
          if (value != null) keys.add(value);
        }
      }
    }
    _linkedViews.removeWhere((view) => view.isDisposed);
    for (final layer in searchAllMarkViews(c)) {
      if (identical(layer.coord, coord)) continue;
      _linkedViews.add(layer);
      for (final element in layer.getAllElements()) {
        if (element is! MarkElement || element.removed) continue;
        final selected = switch (element) {
          LeafElement() => keys.contains(key(element.datum)),
          ElementGroup() => element.elementList.any((e) => keys.contains(key(e.datum))),
          _ => false,
        };
        if (selected && hasSiblings) activeElements.add(element);
        stateApplier.applyToDirty(dirty, layer, element, selected ? stateApplier.setActive : stateApplier.setInactive);
      }
    }
  }
}

class BrushXHighlight extends BrushHighlightInteraction {
  BrushXHighlight({
    Brush? brush,
    super.extentGetter,
    super.onBrushStart,
    super.onBrushUpdate,
    super.onBrushEnd,
    super.onBrushRemove,
    super.siblingElementsOf,
    super.linkCoords,
    super.keyOf,
    super.enable,
    super.events = const [TriggerEvent.drag, TriggerEvent.tap],
  }) : super(brush: brush ?? const Brush(mode: BrushMode.x));
}

class BrushYHighlight extends BrushHighlightInteraction {
  BrushYHighlight({
    Brush? brush,
    super.extentGetter,
    super.onBrushStart,
    super.onBrushUpdate,
    super.onBrushEnd,
    super.onBrushRemove,
    super.siblingElementsOf,
    super.linkCoords,
    super.keyOf,
    super.enable,
    super.events = const [TriggerEvent.drag, TriggerEvent.tap],
  }) : super(brush: brush ?? const Brush(mode: BrushMode.y));
}

final class _BrushHighlightViewCache {
  final int storeRevision;
  final Object? token;
  Set<Element> rawMatched;

  _BrushHighlightViewCache({required this.storeRevision, required this.token, required this.rawMatched});
}
