import 'dart:math' as math;
import 'dart:ui' hide TextStyle;

import 'package:flutter/painting.dart' show TextStyle;
import 'package:flutter/scheduler.dart';
import 'package:graviz/graviz.dart';

typedef TooltipItemPredicate = bool Function(TooltipItem item);
typedef TooltipItemComparator = int Function(TooltipItem a, TooltipItem b);
typedef TooltipGroupKey = Object? Function(MarkView view, MarkElement element);

const Object _nullKey = Object();

class TooltipInteraction extends Interaction {
  final Tooltip? toolTip;
  final bool shared;
  final bool series;
  final bool crosshairs;
  final bool crosshairsX;
  final bool crosshairsY;
  final bool clickLock;
  final bool disableAutoHide;
  final bool preserve;
  final Duration wait;
  final bool leading;
  final bool trailing;
  final TooltipGroupKey? groupKey;
  final TooltipItemPredicate? filter;
  final TooltipItemComparator? sort;
  final List<Indicator>? indicators;

  bool _locked = false;
  CoordView? _lastCoord;
  Offset? _lastCrosshairPosition;
  TooltipMenu? _lastMenu;
  final Map<CoordView, _SelectionIndex> _selectionIndexCache = Map<CoordView, _SelectionIndex>.identity();
  late final List<Indicator> _activeCrosshairs = _resolveActiveCrosshairs();
  Throttler<Offset>? _throttle;
  final bool _adaptiveWait;
  bool _followFrames = false;
  int? _hoverFrame;
  Offset? _pendingPosition;

  TooltipInteraction({
    this.toolTip,
    this.shared = false,
    bool? series,
    this.crosshairs = false,
    this.crosshairsX = false,
    this.crosshairsY = false,
    this.clickLock = false,
    this.disableAutoHide = false,
    this.preserve = false,
    Duration? wait,
    this.leading = true,
    this.trailing = true,
    this.groupKey,
    this.filter,
    this.sort,
    this.indicators,
    super.enable = true,
    super.events = const [TriggerEvent.hover, TriggerEvent.tap],
  }) : series = series ?? shared,
       wait = wait ?? const Duration(milliseconds: 8),
       _adaptiveWait = wait == null && leading && trailing,
       assert(wait == null || wait >= Duration.zero),
       assert(leading || trailing, 'leading 和 trailing 不能同时为 false');

  @override
  void onEnableChanged(bool enabled) {
    if (!enabled) {
      _cancelHover();
      _locked = false;
      if (!preserve && hasContext && !context.actionDispatcher.isDisposed) {
        _hideTooltip(context, force: true);
      }
    }
  }

  @override
  void onDetach(Context context) {
    _cancelHover();
    _throttle?.dispose();
    _throttle = null;
    _selectionIndexCache.clear();
    _locked = false;
    _followFrames = false;
    if (!preserve && hasContext && !context.actionDispatcher.isDisposed) {
      _hideTooltip(context, force: true);
    } else {
      _lastMenu = null;
      _lastCoord = null;
      _lastCrosshairPosition = null;
    }
    super.onDetach(context);
  }

  @override
  void onHoverStart(Context c, GestureEvent event) => _update(c, event.position);

  @override
  void onHoverUpdate(Context c, GestureEvent event) => _update(c, event.position);

  @override
  void onHoverEnd(Context c, GestureEvent event) {
    if (disableAutoHide || _locked) {
      return;
    }
    _cancelHover();
    _hideTooltip(c);
  }

  @override
  void onTap(Context c, GestureEvent event) {
    if (!clickLock) return;
    _cancelHover();
    if (_locked) {
      _locked = false;
      _updateNow(event.position);
      return;
    }
    _updateNow(event.position);
    if (_lastMenu != null) {
      _locked = true;
    }
  }

  void _update(Context c, Offset globalPosition) {
    if (_locked || !enable || isDisposed || !identical(contextOrNull, c) || c.isDisposed) {
      return;
    }
    if (!_followFrames) {
      final throttle = _throttle ??= Throttler(wait: wait, leading: leading, trailing: trailing, callback: _updateNow);
      throttle.call(globalPosition);
      return;
    }
    // 同一帧内只对最新位置做命中与浮层更新
    _pendingPosition = globalPosition;
    _hoverFrame ??= SchedulerBinding.instance.scheduleFrameCallback((_) {
      final position = _pendingPosition;
      _hoverFrame = null;
      _pendingPosition = null;
      if (position == null || isDisposed || !enable || !hasContext) {
        return;
      }
      _updateNow(position);
    });
  }

  void _cancelHover() {
    _throttle?.cancel();
    final frame = _hoverFrame;
    if (frame != null) SchedulerBinding.instance.cancelFrameCallbackWithId(frame);
    _hoverFrame = null;
    _pendingPosition = null;
  }

  void _updateNow(Offset globalPosition) {
    if (isDisposed || !enable || !hasContext) {
      return;
    }
    final c = context;
    final coord = findTopCoord(c, globalPosition, useContainerBox: true);
    if (coord == null) {
      if (!disableAutoHide && !_locked) {
        _hideTooltip(c);
      }
      return;
    }
    final tooltip = _getTooltipConfig(c, coord);
    _followFrames =
        _adaptiveWait &&
        tooltip != null &&
        tooltip.transitionDuration.inMilliseconds <= 0 &&
        tooltip.fixPosition == null;
    if (tooltip == null) {
      if (!disableAutoHide && !_locked) {
        _hideTooltip(c);
      }
      return;
    }
    final selection = series || shared
        ? _findSeriesSelection(c, coord, globalPosition)
        : _findSingleSelection(c, coord, globalPosition);

    if (selection == null || selection.hits.isEmpty) {
      if (!disableAutoHide && !_locked) {
        _hideTooltip(c);
      }
      return;
    }

    final menu = _buildTooltipMenu(c: c, tooltip: tooltip, anchor: globalPosition, selection: selection, coord: coord);
    if (menu == null || menu.itemList.isEmpty) {
      if (!disableAutoHide && !_locked) {
        _hideTooltip(c);
      }
      return;
    }
    final focusGlobal = selection.focusGlobal ?? globalPosition;
    final crosshairChanged = _showCrosshair(c, coord, focusGlobal);
    final menuChanged = _dispatchMenuIfChanged(menu);
    if (menuChanged || crosshairChanged) {
      _dispatchShowEvent(selection, globalPosition, menu);
    }
  }

  Tooltip? _getTooltipConfig(Context c, CoordView coord) {
    final local = toolTip;
    if (local != null) {
      return local;
    }
    final coordTooltip = coord.coord.toolTip;
    if (coordTooltip != null) {
      return coordTooltip;
    }
    for (final view in markViewsOfCoord(coord)) {
      final markTooltip = view.mark.tooltip;
      if (markTooltip != null) {
        return markTooltip;
      }
    }
    return c.option.toolTip;
  }

  _TooltipSelection? _findSingleSelection(Context c, CoordView coord, Offset globalPosition) {
    final hitMap = _hitElementsByView(c, coord, globalPosition);
    if (hitMap.isEmpty) {
      return null;
    }

    final hits = <_TooltipHit>[];
    for (final entry in hitMap.entries) {
      final view = entry.key;
      final elements = entry.value;
      if (!shared || elements.length <= 1) {
        for (final element in elements) {
          hits.add(_TooltipHit(view, element));
        }
        continue;
      }
      hits.addAll(_groupByKey(view, elements, _keyOf(view, elements.first)).map((e) => _TooltipHit(view, e)));
    }
    if (hits.isEmpty) {
      return null;
    }
    return _TooltipSelection(hits: hits, focusGlobal: globalPosition);
  }

  _TooltipSelection? _findSeriesSelection(Context c, CoordView coord, Offset globalPosition) {
    final local = coord.globalToLocal(globalPosition, includeScroll: false);
    if (!coord.windowBox.contains(local)) {
      return null;
    }

    final index = _resolveSeriesSelectionIndex(coord);
    final nearest = index.nearest(_focusAxisValue(coord, globalPosition));
    if (nearest == null) {
      return null;
    }
    List<_TooltipHit> selected;
    if (shared) {
      final key = nearest.sharedKey ?? _keyOf(nearest.hit.view, nearest.hit.element);
      final cached = index.sharedGroups?[_selectionMapKey(key)];
      if (cached != null) {
        selected = List.of(cached);
      } else {
        selected = <_TooltipHit>[nearest.hit];
      }
    } else if (nearest.xKey != null) {
      selected = List.of(index.xGroups[_selectionMapKey(nearest.xKey)] ?? const []);
    } else {
      selected = <_TooltipHit>[nearest.hit];
    }
    if (selected.length > 1) {
      selected.sort((a, b) => a.element.drawOrder.compareTo(b.element.drawOrder));
    }
    return _TooltipSelection(hits: selected, focusGlobal: nearest.centerGlobal);
  }

  _SelectionIndex _resolveSeriesSelectionIndex(CoordView coord) {
    final views = markViewsOfCoord(coord).toList(growable: false);
    final animating = views.any((view) => view.isInAnimation);
    if (!animating) {
      final cached = _selectionIndexCache[coord];
      if (cached != null && cached.matches(coord, views)) {
        return cached;
      }
    } else {
      _selectionIndexCache.remove(coord);
    }

    final entries = <_IndexEntry>[];
    var order = 0;
    for (final view in views) {
      final xScale = view.scaleOf(view.mark, Dim.x);
      for (final element in _markElementsOf(view)) {
        final center = _elementCenterGlobal(view, element);
        if (center == null) {
          continue;
        }
        final focus = _focusAxisValue(coord, center);
        if (!focus.isFinite) {
          continue;
        }
        final xKey = _xKeyOf(view, element, xScale: xScale);
        entries.add(
          _IndexEntry(
            hit: _TooltipHit(view, element),
            centerGlobal: center,
            focus: focus,
            xKey: xKey,
            sharedKey: shared ? _keyOf(view, element, cachedXKey: xKey) : null,
            order: order++,
          ),
        );
      }
    }
    final index = _SelectionIndex(
      coord: coord,
      views: views,
      entries: entries,
      cacheSharedGroups: shared,
      cacheXGroups: !shared,
      sortByFocus: !animating,
      isCircular: coord.coordType.isPolar || coord.coordType.isHelix,
    );
    if (!animating) {
      _selectionIndexCache[coord] = index;
      if (_selectionIndexCache.length > 4) {
        _selectionIndexCache.removeWhere((key, _) => key.isDisposed);
      }
    }
    return index;
  }

  Map<MarkView, List<MarkElement>> _hitElementsByView(Context c, CoordView coord, Offset globalPosition) {
    final result = <MarkView, List<MarkElement>>{};
    final hitMap = InteractionUtil.hitElementsByView(markViewsOfCoord(coord), globalPosition);
    for (final entry in hitMap.entries) {
      result[entry.key] = entry.value.whereType<MarkElement>().toList();
    }
    return result;
  }

  Iterable<MarkElement> _markElementsOf(MarkView view) sync* {
    for (final element in view.getAllElements()) {
      if (element is MarkElement && !element.removed) {
        yield element;
      }
    }
  }

  TooltipMenu? _buildTooltipMenu({
    required Context c,
    required Tooltip tooltip,
    required Offset anchor,
    required _TooltipSelection selection,
    required CoordView coord,
  }) {
    final hits = selection.hits;
    final items = <TooltipItem>[];
    for (final hit in hits) {
      final item = hit.element.buildTooltipItem(hit.view, tooltip);
      if (item == null) {
        continue;
      }
      if (filter != null && !filter!(item)) {
        continue;
      }
      items.add(item);
    }
    if (items.isEmpty) {
      return null;
    }

    if (sort != null) {
      items.sort(sort);
    } else {
      tooltip.order.sort(items);
    }

    return TooltipMenu(
      c.option,
      tooltip,
      anchor,
      _uniqueItems(items),
      title: _resolveTitle(tooltip, hits),
      titleStyle: tooltip.getTitleStyle(c),
    );
  }

  List<TooltipItem> _uniqueItems(List<TooltipItem> items) {
    final seen = <(int, String, String, Object?)>{};
    final result = <TooltipItem>[];
    for (final item in items) {
      final key = (item.markIndex, item.title, item.desc, item.value);
      if (seen.add(key)) {
        result.add(item);
      }
    }
    return result;
  }

  String? _resolveTitle(Tooltip tooltip, List<_TooltipHit> hits) {
    if (tooltip.title != null) {
      return tooltip.title;
    }
    for (final hit in hits) {
      final element = hit.element;
      if (element is! LeafElement) {
        continue;
      }
      final x = _stringify(element.datum.rowDimData(Dim.x));
      if (x.isNotEmpty) {
        return x;
      }
    }
    return null;
  }

  bool _showCrosshair(Context c, CoordView coord, Offset globalPosition) {
    if (!(crosshairs || crosshairsX || crosshairsY)) {
      return false;
    }
    final lastCoord = _lastCoord;
    if (identical(lastCoord, coord) && _lastCrosshairPosition == globalPosition) {
      return false;
    }
    if (lastCoord != null && !identical(lastCoord, coord)) {
      dispatchAction(CoordIndicatorAction.hide(coord: lastCoord.coord));
    }
    _lastCoord = coord;
    _lastCrosshairPosition = globalPosition;
    dispatchAction(CoordIndicatorAction.show(coord: coord.coord, config: _activeCrosshairs, position: globalPosition));
    return true;
  }

  List<Indicator> _resolveActiveCrosshairs() {
    final showX = crosshairsX || crosshairs;
    final showY = crosshairsY || crosshairs;
    final source = indicators ?? _defaultCrosshair();
    return source.where((e) => e.axisDim == AxisDim.x ? showX : showY).toList(growable: false);
  }

  List<Indicator> _defaultCrosshair() {
    final showX = crosshairsX || crosshairs;
    final showY = crosshairsY || crosshairs;
    const visible = PaintStyle.stroke(strokeColor: Color(0x801B1E23), strokeWidth: 1);
    const label = LabelStyle(textStyle: TextStyle(fontSize: 0, color: Color(0x00000000)));
    return [
      if (showX)
        const Indicator(
          axisDim: AxisDim.x,
          style: visible,
          label: label,
          requireInsideCoord: true,
          overflow: IndicatorOverflow.hide,
          triggerMode: IndicatorTriggerMode.autoHideOutside,
        ),
      if (showY)
        const Indicator(
          axisDim: AxisDim.y,
          style: visible,
          label: label,
          requireInsideCoord: true,
          overflow: IndicatorOverflow.hide,
          triggerMode: IndicatorTriggerMode.autoHideOutside,
        ),
    ];
  }

  void _hideTooltip(Context c, {bool force = false}) {
    if (!force && (disableAutoHide || _locked)) {
      return;
    }
    final wasVisible = _lastMenu != null;
    _lastMenu = null;
    if (wasVisible) {
      dispatchAction(const TooltipAction(menu: null));
      c.dispatchEvent(TooltipEvent(op: TooltipOp.hide, tooltipId: 'tooltip'));
    }
    _hideCrosshair(c);
  }

  void _hideCrosshair(Context c) {
    final coord = _lastCoord;
    _lastCoord = null;
    _lastCrosshairPosition = null;
    if (coord == null) {
      return;
    }
    dispatchAction(CoordIndicatorAction.hide(coord: coord.coord));
  }

  bool _dispatchMenuIfChanged(TooltipMenu menu) {
    final last = _lastMenu;
    if (last != null) {
      if (last == menu) {
        return false;
      }
      if (menu.toolTip.fixPosition != null && last.contentEquals(menu)) {
        return false;
      }
    }
    _lastMenu = menu;
    dispatchAction(TooltipAction(menu: menu));
    return true;
  }

  void _dispatchShowEvent(_TooltipSelection selection, Offset position, TooltipMenu menu) {
    context.dispatchEvent(
      TooltipEvent(
        op: TooltipOp.show,
        tooltipId: 'tooltip',
        position: position,
        items: menu.itemList,
        anchorPosition: selection.focusGlobal,
      ),
    );
  }

  List<MarkElement> _groupByKey(MarkView view, List<MarkElement> elements, Object? key) {
    return elements.where((element) => _sameKey(_keyOf(view, element), key)).toList(growable: false);
  }

  Object? _keyOf(MarkView view, MarkElement element, {Object? cachedXKey}) {
    final custom = groupKey?.call(view, element);
    if (custom != null) {
      return custom;
    }
    return cachedXKey ?? _xKeyOf(view, element) ?? _seriesKeyOf(element) ?? element.id;
  }

  Object? _xKeyOf(MarkView view, MarkElement element, {Scale? xScale}) {
    final scale = xScale ?? view.scaleOf(view.mark, Dim.x);
    if (element is LeafElement) {
      return element.datum.rowDimData(Dim.x) ?? PositionPicker.pick(element.datum, scale, isX: true)?.value;
    }
    if (element is ElementGroup && element.elementList.isNotEmpty) {
      final datum = element.elementList.first.datum;
      return datum.rowDimData(Dim.x) ?? PositionPicker.pick(datum, scale, isX: true)?.value;
    }
    return null;
  }

  Object? _seriesKeyOf(MarkElement element) {
    if (element is LeafElement) {
      return element.datum.pickSeriesValue().value;
    }
    if (element is ElementGroup) {
      return element.series.value;
    }
    return null;
  }

  bool _sameKey(Object? a, Object? b) => (a ?? _nullKey) == (b ?? _nullKey);

  Object _selectionMapKey(Object? key) => key ?? _nullKey;

  double _focusAxisValue(CoordView coord, Offset globalPosition) {
    final local = coord.globalToLocal(globalPosition, includeScroll: false);
    if (coord.coordType.isPolar || coord.coordType.isHelix) {
      final content = coord.windowBox;
      final center = content.center;
      return math.atan2(local.dy - center.dy, local.dx - center.dx);
    }
    return coord.visualAxisOf(AxisDim.x).isX ? local.dx : local.dy;
  }

  Offset? _elementCenterGlobal(MarkView view, MarkElement element) {
    final center = element.boundary.boxCenter;
    return view.localToGlobal(center, includeScroll: true);
  }

  String _stringify(Object? value) {
    if (value == null) {
      return '';
    }
    if (value is DateTime) {
      final y = value.year.toString().padLeft(4, '0');
      final m = value.month.toString().padLeft(2, '0');
      final d = value.day.toString().padLeft(2, '0');
      return '$y-$m-$d';
    }
    return '$value';
  }
}

final class _TooltipSelection {
  final List<_TooltipHit> hits;
  final Offset? focusGlobal;

  const _TooltipSelection({required this.hits, this.focusGlobal});
}

final class _TooltipHit {
  final MarkView view;
  final MarkElement element;

  const _TooltipHit(this.view, this.element);
}

final class _IndexEntry {
  final _TooltipHit hit;
  final Offset centerGlobal;
  final double focus;
  final Object? xKey;
  final Object? sharedKey;
  final int order;

  const _IndexEntry({
    required this.hit,
    required this.centerGlobal,
    required this.focus,
    required this.xKey,
    required this.sharedKey,
    required this.order,
  });
}

final class _ViewIndexSignature {
  final MarkView view;
  final int layoutVersion;
  final int storeRevision;
  final Offset globalOffset;
  final double scrollX;
  final double scrollY;

  _ViewIndexSignature.of(this.view)
    : layoutVersion = view.layoutVersion,
      storeRevision = view.elementStore.revision,
      globalOffset = view.globalOffset,
      scrollX = view.scrollX,
      scrollY = view.scrollY;

  bool matches(MarkView other) =>
      identical(view, other) &&
      layoutVersion == other.layoutVersion &&
      storeRevision == other.elementStore.revision &&
      globalOffset == other.globalOffset &&
      scrollX == other.scrollX &&
      scrollY == other.scrollY;
}

final class _SelectionIndex {
  final CoordView coord;
  final int _coordLayoutVersion;
  final Offset _coordGlobalOffset;
  final Rect _coordWindowBox;
  final Offset _coordContentScale;
  final Offset _coordContentTranslation;
  final List<_ViewIndexSignature> _viewSignatures;
  final List<MarkView> views;
  final List<_IndexEntry> entries;
  final List<_IndexEntry> _sortedEntries;
  final bool _isSortedByFocus;
  final bool _isCircular;
  final Map<Object, List<_TooltipHit>>? sharedGroups;
  final Map<Object, List<_TooltipHit>> xGroups;

  _SelectionIndex({
    required this.coord,
    required this.views,
    required this.entries,
    required bool cacheSharedGroups,
    required bool cacheXGroups,
    required bool sortByFocus,
    required bool isCircular,
  }) : _coordLayoutVersion = coord.layoutVersion,
       _coordGlobalOffset = coord.globalOffset,
       _coordWindowBox = coord.windowBox,
       _coordContentScale = coord.contentScale,
       _coordContentTranslation = coord.contentTranslation,
       _viewSignatures = List<_ViewIndexSignature>.generate(
         views.length,
         (i) => _ViewIndexSignature.of(views[i]),
         growable: false,
       ),
       _sortedEntries = sortByFocus ? (List.of(entries)..sort(_compareEntries)) : const [],
       _isSortedByFocus = sortByFocus,
       _isCircular = isCircular,
       sharedGroups = cacheSharedGroups ? _groupEntries(entries, (entry) => entry.sharedKey) : null,
       xGroups = cacheXGroups ? _groupEntries(entries, (entry) => entry.xKey) : const {};

  bool matches(CoordView targetCoord, List<MarkView> targetViews) {
    if (!identical(coord, targetCoord) ||
        _coordLayoutVersion != targetCoord.layoutVersion ||
        _coordGlobalOffset != targetCoord.globalOffset ||
        _coordWindowBox != targetCoord.windowBox ||
        _coordContentScale != targetCoord.contentScale ||
        _coordContentTranslation != targetCoord.contentTranslation ||
        _viewSignatures.length != targetViews.length) {
      return false;
    }
    for (var i = 0; i < targetViews.length; i++) {
      if (!_viewSignatures[i].matches(targetViews[i])) {
        return false;
      }
    }
    return true;
  }

  _IndexEntry? nearest(double focus) {
    if (!focus.isFinite || entries.isEmpty) {
      return null;
    }
    if (!_isSortedByFocus) {
      return _nearestLinear(focus);
    }
    final upperIndex = _lowerBound(focus);
    _IndexEntry? result;
    if (upperIndex < _sortedEntries.length) {
      result = _sortedEntries[upperIndex];
    }
    if (upperIndex > 0) {
      final lowerFocus = _sortedEntries[upperIndex - 1].focus;
      final lower = _sortedEntries[_lowerBound(lowerFocus)];
      if (result == null || _isNearer(lower, result, focus)) {
        result = lower;
      }
    }
    // 极坐标/螺旋坐标在 ±π 接缝处首尾相邻，需同时检查首尾两端候选
    if (_isCircular && _sortedEntries.length > 1) {
      final first = _sortedEntries.first;
      if (result == null || _isNearer(first, result, focus)) {
        result = first;
      }
      final lastFocus = _sortedEntries.last.focus;
      final last = _sortedEntries[_lowerBound(lastFocus)];
      if (_isNearer(last, result, focus)) {
        result = last;
      }
    }
    return result;
  }

  _IndexEntry? _nearestLinear(double focus) {
    _IndexEntry? result;
    var distance = double.infinity;
    for (final entry in entries) {
      final nextDistance = _focusDistance(entry.focus, focus);
      if (nextDistance < distance) {
        result = entry;
        distance = nextDistance;
      }
    }
    return result;
  }

  int _lowerBound(double focus) {
    var low = 0;
    var high = _sortedEntries.length;
    while (low < high) {
      final mid = low + ((high - low) >> 1);
      if (_sortedEntries[mid].focus < focus) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low;
  }

  double _focusDistance(double a, double b) {
    final diff = (a - b).abs();
    if (!_isCircular) {
      return diff;
    }
    final wrapped = (math.pi * 2 - diff).abs();
    return wrapped < diff ? wrapped : diff;
  }

  bool _isNearer(_IndexEntry candidate, _IndexEntry current, double focus) {
    final candidateDistance = _focusDistance(candidate.focus, focus);
    final currentDistance = _focusDistance(current.focus, focus);
    return candidateDistance < currentDistance ||
        (candidateDistance == currentDistance && candidate.order < current.order);
  }

  static int _compareEntries(_IndexEntry a, _IndexEntry b) {
    final focusOrder = a.focus.compareTo(b.focus);
    return focusOrder == 0 ? a.order.compareTo(b.order) : focusOrder;
  }

  static Map<Object, List<_TooltipHit>> _groupEntries(
    List<_IndexEntry> entries,
    Object? Function(_IndexEntry entry) keyOf,
  ) {
    final result = <Object, List<_TooltipHit>>{};
    for (final entry in entries) {
      final key = keyOf(entry) ?? _nullKey;
      result.putIfAbsent(key, () => <_TooltipHit>[]).add(entry.hit);
    }
    return result;
  }
}
