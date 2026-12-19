import 'dart:ui' hide TextStyle;

import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/gestures.dart' show PointerDownEvent, PointerEvent;
import 'package:flutter/painting.dart' show TextStyle;
import 'package:flutter/scheduler.dart' hide Priority;
import 'package:graviz/graviz.dart';

typedef TooltipItemPredicate = bool Function(TooltipItem item);
typedef TooltipItemComparator = int Function(TooltipItem a, TooltipItem b);
typedef TooltipGroupKey = Object? Function(MarkView view, MarkElement element);

/// 索引使用原始数据行号，坐标使用图表画布局部逻辑像素
final class TooltipTarget {
  final int? index;
  final bool Function(Datum datum)? matches;
  final Offset? position;
  final Mark? mark;
  final Coord? coord;

  const TooltipTarget.index(int row, {this.mark, this.coord}) : index = row, matches = null, position = null;

  const TooltipTarget.where(bool Function(Datum datum) predicate, {this.mark, this.coord})
    : matches = predicate,
      index = null,
      position = null;

  const TooltipTarget.position(Offset point, {this.coord})
    : position = point,
      index = null,
      matches = null,
      mark = null;
}

/// 提示框交互联动显示的十字指示线模式
enum Crosshair { none, x, y, all }

/// 提示框交互
///
/// 负责响应悬停与点击事件、维护共享模式空间索引与同组内容缓存、
/// 结合 [TooltipContentBuilder] 生成提示框菜单并驱动浮层与十字指示线更新
class TooltipInteraction extends Interaction {
  /// 当前交互的提示框配置，未指定时依次查找坐标系、图层和图表的配置
  final Tooltip? toolTip;

  /// 首次完成布局后定位；异步数据未就绪时等待后续绘制
  final TooltipTarget? initialTarget;
  final List<Mark> marks;
  final bool Function(Mark mark)? markFilter;
  final bool activeMarker;

  /// 按提示条目的系列颜色等动态设置样式
  final PaintStyle Function(TooltipItem item)? markerStyleBuilder;
  final double markerRadius;

  /// 自定义菜单锚点（画布坐标），不改变命中的数据和指示线。
  /// 通过索引或条件定位时，target 为对应图元，指针定位时为 null。
  final Offset Function(MarkView view, Offset position, LeafElement? target)? anchor;

  /// 点击时更新提示框，允许后续悬停继续更新。clickLock 启用时优先锁定。
  final bool showOnTap;
  final void Function(TooltipEvent event)? onChange;
  final void Function(TooltipEvent event)? onHide;
  TooltipTarget? _pendingTarget;
  TooltipTarget? _visibleTarget;
  bool _refresh = false;

  /// 是否共享提示框，默认只显示指针直接命中的图元
  /// 开启后沿 X 轴查找最近的图元，汇总各图层中与其分组键相同的图元，分组规则见 [groupKey]
  final bool shared;

  /// 是否优先以系列/颜色分组值作为条目名称，与 AntV G2 `interaction.tooltip.groupName` 一致
  /// 设为 `false` 时始终使用值通道的字段名（或维度名）作为条目名称
  final bool groupName;

  /// 配置 X轴和 Y轴指示线 默认为none
  final Crosshair crosshair;

  /// 是否允许点击锁定提示框，锁定后忽略悬停更新，再次点击解锁并按点击位置更新
  final bool clickLock;

  /// 悬停结束或未命中有效条目时，是否保留当前提示框和指示线
  final bool disableAutoHide;

  /// 禁用或移除交互时，是否保留当前提示框和指示线
  final bool keep;

  /// 悬停更新的节流间隔，默认为 8 毫秒，设为 [Duration.zero] 时每次都立即更新
  /// 未指定间隔且 [leading] 和 [trailing] 均开启时，无过渡动画且位置不固定的提示框会按帧更新
  final Duration wait;

  /// 是否在节流间隔开始时立即处理首次悬停事件
  final bool leading;

  /// 是否在节流间隔结束时使用最新的待处理位置更新提示框。与 [leading] 至少启用一项
  final bool trailing;

  /// [shared] 模式下的图元分组函数。未指定或返回 `null` 时，依次取 X 值、系列值和图元 ID 作为分组键
  final TooltipGroupKey? groupKey;

  /// 提示项过滤函数，返回 `true` 的条目参与排序和展示
  final TooltipItemPredicate? filter;

  /// 提示项排序函数，未指定时使用 [Tooltip.order]，排序后仅保留重复项中的第一项
  final TooltipItemComparator? sort;

  /// 自定义指示线配置，仅使用已启用轴的配置，未指定时使用默认指示线
  final List<Indicator>? indicators;

  /// 是否允许根据提示框的过渡动画和固定位置设置切换到按帧更新
  final bool _adaptiveWait;

  //================================================
  //==================运行期数据======================
  //================================================

  /// 按坐标系实例缓存的图元索引，图层动画期间跳过缓存
  final _selectionIndexCache = Map<CoordView, TooltipSelectionIndex>.identity();

  /// 按启用的轴筛选出的指示线配置
  late final List<Indicator> _activeCrosshairs = _resolveActiveCrosshairs();

  /// 基于 AntV G2 规则的标题与条目构建器
  late final _contentBuilder = TooltipContentBuilder(groupName: groupName, filter: filter, sort: sort);

  /// 当前提示框是否已被点击锁定
  bool _locked = false;

  /// 十字指示线控制器（去重、跨坐标系切换与安全隐藏）
  final CoordIndicatorController _crosshairController = CoordIndicatorController();

  /// 最近一次派发的提示框菜单，隐藏后清空
  TooltipMenu? _lastMenu;

  /// 同组悬停快路径缓存：共享模式下指针仍在同一分组时直接复用菜单内容，仅更新锚点
  TooltipSelectionIndex? _lastContentIndex;
  Object? _lastContentGroupKey;
  ChartTheme? _lastContentTheme;

  /// 按时间间隔处理悬停更新的节流器
  late final _throttle = createThrottler<Offset>(
    wait: wait,
    leading: leading,
    trailing: trailing,
    callback: _updateNow,
  );

  /// 按帧合并悬停更新（延后至下一帧提交最新位置）
  late final _frameCoalescer = createFrameCoalescer<Offset>(
    leading: false,
    callback: _updateNow,
  );

  /// 当前是否将同一帧内的悬停更新合并为一次
  bool _followFrames = false;

  /// 悬停更新或取消时递增，防止拖动结束后的异步恢复覆盖新的悬停状态
  int _moveVersion = 0;

  /// 开始拖动数据点前是否有需要在拖动结束后恢复的提示框
  bool _restoreAfterMove = false;

  TooltipInteraction({
    this.toolTip,
    this.initialTarget,
    this.marks = const [],
    this.markFilter,
    this.activeMarker = false,
    this.markerStyleBuilder,
    this.anchor,
    this.showOnTap = false,
    this.markerRadius = 4,
    this.onChange,
    this.onHide,
    this.shared = false,
    this.groupName = true,
    this.crosshair = Crosshair.none,
    this.clickLock = false,
    this.disableAutoHide = false,
    this.keep = false,
    Duration? wait,
    this.leading = true,
    this.trailing = true,
    this.groupKey,
    this.filter,
    this.sort,
    this.indicators,
    super.enable = true,
    super.events = const [TriggerEvent.hover, TriggerEvent.tap],
  }) : wait = wait ?? const Duration(milliseconds: 8),
       _adaptiveWait = wait == null && leading && trailing,
       assert(markerRadius > 0 && markerRadius.isFinite),
       assert(wait == null || wait >= Duration.zero),
       assert(leading || trailing, 'leading 和 trailing 不能同时为 false');

  @override
  Iterable<MarkView> markViewsOfCoord(CoordView coord) => super
      .markViewsOfCoord(coord)
      .where((view) => (marks.isEmpty || marks.contains(view.mark)) && (markFilter?.call(view.mark) ?? true));

  @override
  void onInit(Context context) {
    super.onInit(context);
    _pendingTarget = initialTarget;
    listenAfterRender(
      context,
      () {
        final target = _pendingTarget ?? (_refresh ? _visibleTarget : null);
        _refresh = false;
        if (target == null) return;
        if (_resolveTarget(context, target) || _restoreSharedGroup(context, target)) {
          _pendingTarget = null;
        } else if (_lastMenu != null) {
          _hideTooltip(context, force: true);
        }
      },
      onAfterLayout: () {
        if (enable && _visibleTarget != null) _refresh = true;
      },
      shouldSchedule: () {
        // 图层的元素可能在图表布局之后才提交，尤其是异步刷新图例过滤结果时
        final index = _lastContentIndex;
        if (!_refresh && _visibleTarget != null && index != null && !index.coord.isDisposed) {
          _refresh = !index.matches(index.coord, markViewsOfCoord(index.coord));
        }
        return _refresh || _pendingTarget != null;
      },
    );
    void invalidate(ChartEvent _) {
      _selectionIndexCache.clear();
      _refresh = _visibleTarget != null;
    }

    listenEvent<SetFilterEvent>(context, invalidate, guardEnabled: false);
    listenEvent<ClearFilter>(context, invalidate, guardEnabled: false);
    listenEvent<LegendSelectChangedEvent>(context, invalidate, guardEnabled: false);
  }

  // 禁用初始系列后仍展示同组的其它条目，不能跳到相邻日期或其它坐标系
  bool _restoreSharedGroup(Context c, TooltipTarget target) {
    final last = _lastContentIndex;
    final group = _lastContentGroupKey;
    if (!shared || target != _visibleTarget || last == null || group == null || target.position != null) return false;
    final coord = last.coord;
    if (coord.isDisposed || !coord.hasSize || !coord.isInteractive) return false;
    final tooltip = _getTooltipConfig(c, coord);
    if (tooltip == null) return false;
    final index = _resolveSelectionIndex(coord);
    final hits = index.groups[group];
    if (hits == null || hits.isEmpty) return false;
    final first = hits.first;
    final center = InteractionUtil.leafCenterGlobal(first.view, first.leaf);
    if (center == null) return false;
    final selection = TooltipSelection(hits: hits, focusGlobal: center, index: index, groupKey: group);
    final previous = _lastMenu?.anchor;
    // 图例切换时沿用菜单位置，指示线和圆点仍以可见数据为准。
    final position = anchor == null && previous != null && previous.dx == center.dx ? previous : center;
    return _showSelection(c, coord, tooltip, position, selection, target: target, targetHit: first);
  }

  /// 立即定位。返回 false 表示没有可展示的命中项
  bool showTooltip(TooltipTarget target) {
    final c = contextOrNull;
    if (c == null || c.isDisposed || !enable) return false;
    _cancelHover();
    _locked = false;
    _pendingTarget = null;
    final shown = _resolveTarget(c, target);
    if (!shown) _hideTooltip(c, force: true);
    return shown;
  }

  void hideTooltip() {
    _cancelHover();
    _pendingTarget = null;
    _locked = false;
    final c = contextOrNull;
    if (c != null && !c.isDisposed) _hideTooltip(c, force: true);
  }

  bool _resolveTarget(Context c, TooltipTarget target) {
    final point = target.position;
    if (point != null) {
      if (!point.isFinite) return false;
      final view = target.coord == null
          ? findTopCoord(c, point)
          : searchCoords(c, point).where((v) => v.coord == target.coord).firstOrNull;
      if (view == null) return false;
      final tooltip = _getTooltipConfig(c, view);
      if (tooltip == null) return false;
      final selection = shared ? _findSharedSelection(view, point) : _findSingleSelection(view, point);
      return _showSelection(c, view, tooltip, point, selection, target: target);
    }
    for (final coord in c.viewManager.coordViews.reversed) {
      if (!coord.hasSize || !coord.isInteractive || (target.coord != null && target.coord != coord.coord)) continue;
      final tooltip = _getTooltipConfig(c, coord);
      if (tooltip == null) continue;
      final index = _resolveSelectionIndex(coord);
      for (final entry in index.entries) {
        final hit = entry.hit;
        if (target.mark != null && !identical(hit.view.mark, target.mark)) continue;
        final datum = hit.leaf.datum;
        if (!(target.matches?.call(datum) ?? (datum.rowData.index == target.index))) continue;
        final selection = TooltipSelection(
          hits: shared ? index.groups[entry.groupKey]! : [hit],
          focusGlobal: entry.centerGlobal,
          index: shared ? index : null,
          groupKey: entry.groupKey,
        );
        return _showSelection(c, coord, tooltip, entry.centerGlobal, selection, target: target, targetHit: hit);
      }
    }
    return false;
  }

  bool _visible(LeafElement leaf) {
    final item = context.legendManager[leaf.datum.rawSeriesKey()];
    return item == null || !item.disabled || !item.effectMarks.contains(leaf.mark);
  }

  @override
  OverlayWidget buildOverlay(ChartOption option, ChartController controller) {
    final widget = TooltipWidget(option: option, controller: controller, useCanvasOffset: false);
    return OverlayWidget(widget: widget, level: Priority.highest);
  }

  @override
  void onEnableChanged(bool enabled) {
    if (enabled && _pendingTarget != null) {
      final target = _pendingTarget!;
      if (_resolveTarget(context, target)) _pendingTarget = null;
    }
    if (!enabled) {
      _cancelHover();
      _locked = false;
      if (!keep && hasContext) {
        _hideTooltip(context, force: true);
      }
    }
  }

  @override
  void onDetach(Context context) {
    _cancelHover();
    _selectionIndexCache.clear();
    _locked = false;
    _followFrames = false;
    _pendingTarget = null;
    _refresh = false;
    if (!keep) {
      _hideTooltip(context, force: true);
    } else {
      _clearMenuCache();
      _crosshairController.reset();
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

  /// 显式注册 TriggerEvent.point 时在按下瞬间展示，不等待点击识别
  @override
  void onPoint(Context c, PointerEvent event) {
    if (event is PointerDownEvent && !_locked) _update(c, event.localPosition);
  }

  @override
  void onTap(Context c, GestureEvent event) {
    if (!clickLock && !showOnTap) return;
    _cancelHover();
    if (!clickLock) {
      _updateNow(event.position);
      return;
    }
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
    _moveVersion++;
    if (!_followFrames) {
      _throttle.call(globalPosition);
      return;
    }
    // 同一帧内只对最新位置做命中与浮层更新
    _frameCoalescer.call(globalPosition);
  }

  void _cancelHover() {
    _moveVersion++;
    _restoreAfterMove = false;
    _throttle.cancel();
    _frameCoalescer.cancel();
  }

  /// 预览层负责显示拖动值，暂时收起旧数据的提示框和十字线
  @internal
  void beginPointMove(Context c) {
    if (!enable || _locked || !identical(contextOrNull, c)) return;
    _cancelHover();
    _restoreAfterMove = _lastMenu != null;
    _hideTooltip(c, force: true);
  }

  /// 布局可能使顶点离开鼠标位置，按原行重新取图元，沿用提示框的分组和格式化。
  @internal
  Future<void> endPointMove(Context c, MarkView view, int index, {required bool committed}) async {
    if (!enable || _locked || !identical(contextOrNull, c) || c.isDisposed) return;
    if (!_restoreAfterMove && _lastMenu == null) return;
    _cancelHover();
    final version = _moveVersion;
    if (committed) {
      await c.dataManager.flushNow();
      await SchedulerBinding.instance.endOfFrame;
    }
    if (version != _moveVersion || view.isDisposed || !view.isInteractive || c.isDisposed) return;
    final coord = view.coord;
    final tooltip = _getTooltipConfig(c, coord);
    if (tooltip == null) return;
    final target = _findLeafByRowIndex(view, index);
    if (target == null) return;
    final anchor = InteractionUtil.leafCenterGlobal(view, target.leaf);
    if (anchor == null) return;
    final key = shared ? _keyOf(view, target.leaf, xScale: view.scaleOf(view.mark, Dim.x)) : null;
    final hits = <TooltipHit>[];
    for (final layer in markViewsOfCoord(coord)) {
      if (!shared && !identical(layer.mark.dataProvider, view.mark.dataProvider)) continue;
      final layerXScale = shared ? layer.scaleOf(layer.mark, Dim.x) : null;
      _collectHits(layer, (leaf, parentGroup, drawOrder) {
        final match = shared ? _keyOf(layer, leaf, xScale: layerXScale) == key : leaf.datum.rowData.index == index;
        if (match) {
          hits.add(TooltipHit(layer, leaf, parentGroup: parentGroup, drawOrder: drawOrder));
        }
      });
    }
    _showSelection(c, coord, tooltip, anchor, TooltipSelection(hits: hits, focusGlobal: anchor));
  }

  void _updateNow(Offset globalPosition) {
    if (isDisposed || !enable || !hasContext) {
      return;
    }
    _pendingTarget = null;
    final c = context;
    final coord = findTopCoord(c, globalPosition, useContainerBox: true);
    if (coord == null) {
      _hideTooltip(c);
      return;
    }
    final tooltip = _getTooltipConfig(c, coord);
    _followFrames =
        _adaptiveWait &&
        tooltip != null &&
        tooltip.transitionDuration.inMilliseconds <= 0 &&
        tooltip.fixPosition == null;
    if (tooltip == null) {
      _hideTooltip(c);
      return;
    }
    final selection = shared
        ? _findSharedSelection(coord, globalPosition)
        : _findSingleSelection(coord, globalPosition);
    _showSelection(c, coord, tooltip, globalPosition, selection);
  }

  bool _showSelection(
    Context c,
    CoordView coord,
    Tooltip tooltip,
    Offset globalPosition,
    TooltipSelection? selection, {
    TooltipTarget? target,
    TooltipHit? targetHit,
  }) {
    if (selection == null || selection.hits.isEmpty) {
      _hideTooltip(c);
      return false;
    }

    final position =
        anchor?.call(targetHit?.view ?? selection.hits.first.view, globalPosition, targetHit?.leaf) ?? globalPosition;
    var menu =
        _reuseMenuIfSameGroup(c, tooltip, position, selection) ??
        _contentBuilder.build(
          context: c,
          coord: coord,
          menuTooltip: tooltip,
          interactionTooltip: toolTip,
          anchor: position,
          hits: selection.hits,
        );
    if (menu == null || menu.itemList.isEmpty) {
      _hideTooltip(c);
      return false;
    }

    _visibleTarget = target ?? TooltipTarget.position(globalPosition, coord: coord.coord);
    if (activeMarker && menu.markers.isEmpty) {
      final seen = Set<LeafElement>.identity();
      final markers = <InteractionMarker>[];
      for (final item in menu.itemList) {
        if (!seen.add(item.element)) continue;
        final view = c.viewManager.markViewMap[item.mark];
        if (view == null) continue;
        final center = InteractionUtil.leafCenterGlobal(view, item.element);
        if (center == null) continue;
        final style =
            markerStyleBuilder?.call(item) ??
            PaintStyle(fillColor: const Color(0xffffffff), strokeColor: item.style.pickColor, strokeWidth: 1.5);
        markers.add((center: center, radius: markerRadius, style: style));
      }
      menu = menu.copyWith(markers: markers);
    }
    _lastContentIndex = selection.index;
    _lastContentGroupKey = selection.groupKey;
    _lastContentTheme = c.option.theme;

    final focusGlobal = selection.focusGlobal ?? globalPosition;
    final crosshairChanged = _showCrosshair(c, coord, focusGlobal);
    final menuChanged = _dispatchMenuIfChanged(menu);
    if (menuChanged || crosshairChanged) {
      _dispatchShowEvent(selection, globalPosition, menu);
    }
    return true;
  }

  TooltipMenu? _reuseMenuIfSameGroup(Context c, Tooltip tooltip, Offset anchor, TooltipSelection selection) {
    final index = selection.index;
    final lastMenu = _lastMenu;
    if (index == null ||
        lastMenu == null ||
        !identical(index, _lastContentIndex) ||
        selection.groupKey != _lastContentGroupKey ||
        !identical(lastMenu.option, c.option) ||
        !identical(_lastContentTheme, c.option.theme) ||
        lastMenu.toolTip != tooltip) {
      return null;
    }
    return lastMenu.anchor == anchor ? lastMenu : lastMenu.copyWith(anchor: anchor);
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

  TooltipSelection? _findSingleSelection(CoordView coord, Offset globalPosition) {
    final hitMap = InteractionUtil.hitElementsByView(markViewsOfCoord(coord), globalPosition);
    if (hitMap.isEmpty) {
      return null;
    }
    final hits = <TooltipHit>[];
    Offset? groupFocus;
    var hasDirectLeaf = false;

    for (final entry in hitMap.entries) {
      final view = entry.key;
      for (final element in entry.value) {
        if (element is LeafElement) {
          if (element.removed || !_visible(element)) continue;
          hasDirectLeaf = true;
          hits.add(TooltipHit(view, element));
        } else if (element is ElementGroup) {
          if (element.removed) continue;
          final resolved = TooltipUtil.resolveNearestLeafInGroup(
            coord,
            view,
            element,
            globalPosition,
            visible: _visible,
          );
          if (resolved != null) {
            groupFocus ??= resolved.centerGlobal;
            hits.add(TooltipHit(view, resolved.leaf, parentGroup: element, drawOrder: element.drawOrder));
          }
        }
      }
    }
    if (hits.isEmpty) {
      return null;
    }
    return TooltipSelection(hits: hits, focusGlobal: hasDirectLeaf ? globalPosition : (groupFocus ?? globalPosition));
  }

  TooltipSelection? _findSharedSelection(CoordView coord, Offset globalPosition) {
    final local = coord.globalToLocal(globalPosition, includeScroll: false);
    if (!coord.windowBox.contains(local)) {
      return null;
    }

    final index = _resolveSelectionIndex(coord);
    final nearest = index.nearest(
      TooltipUtil.focusAxisValueOf(coord, globalPosition),
      pointer: crosshair == Crosshair.y || crosshair == Crosshair.all ? globalPosition : null,
    );
    if (nearest == null) {
      return null;
    }
    final selected = index.groups[nearest.groupKey] ?? <TooltipHit>[nearest.hit];
    return TooltipSelection(
      hits: selected,
      focusGlobal: nearest.centerGlobal,
      index: index,
      groupKey: nearest.groupKey,
    );
  }

  TooltipSelectionIndex _resolveSelectionIndex(CoordView coord) {
    final coordViews = markViewsOfCoord(coord);
    var animating = false;
    for (final view in coordViews) {
      if (view.isInAnimation) {
        animating = true;
        break;
      }
    }
    if (!animating) {
      final cached = _selectionIndexCache[coord];
      if (cached != null && cached.matches(coord, coordViews)) {
        return cached;
      }
    } else {
      _selectionIndexCache.remove(coord);
    }

    final views = coordViews.toList(growable: false);
    final entries = <TooltipIndexEntry>[];
    var order = 0;
    for (final view in views) {
      final xScale = view.scaleOf(view.mark, Dim.x);
      final yScale = view.scaleOf(view.mark, Dim.y);
      _collectHits(view, (leaf, parentGroup, drawOrder) {
        final center = InteractionUtil.leafCenterGlobal(view, leaf, xScale: xScale, yScale: yScale);
        if (center == null) {
          return;
        }
        final focus = TooltipUtil.focusAxisValueOf(coord, center);
        if (!focus.isFinite) {
          return;
        }
        entries.add(
          TooltipIndexEntry(
            hit: TooltipHit(view, leaf, parentGroup: parentGroup, drawOrder: drawOrder),
            centerGlobal: center,
            focus: focus,
            groupKey: _keyOf(view, leaf, xScale: xScale),
            order: order++,
          ),
        );
      });
    }

    final index = TooltipSelectionIndex(
      coord: coord,
      views: views,
      entries: entries,
      sortByFocus: !animating,
      isCircular: TooltipUtil.isCircularCoord(coord),
    );
    if (!animating) {
      _selectionIndexCache[coord] = index;
      if (_selectionIndexCache.length > 4) {
        InteractionUtil.pruneDisposed(_selectionIndexCache);
      }
    }
    return index;
  }

  void _collectHits(
    MarkView view,
    void Function(LeafElement leaf, ElementGroup? parentGroup, int drawOrder) visit,
  ) {
    for (final element in view.elementStore.values()) {
      if (element is LeafElement) {
        if (!element.removed && _visible(element)) {
          visit(element, null, element.drawOrder);
        }
      } else if (element is ElementGroup) {
        if (element.removed) {
          continue;
        }
        final groupOrder = element.drawOrder;
        for (final leaf in element.elementList) {
          if (!leaf.removed && _visible(leaf)) {
            visit(leaf, element, groupOrder);
          }
        }
      }
    }
  }

  TooltipHit? _findLeafByRowIndex(MarkView view, int rowIndex) {
    TooltipHit? result;
    _collectHits(view, (leaf, parentGroup, drawOrder) {
      if (result == null && leaf.datum.rowData.index == rowIndex) {
        result = TooltipHit(view, leaf, parentGroup: parentGroup, drawOrder: drawOrder);
      }
    });
    return result;
  }

  bool _showCrosshair(Context c, CoordView coord, Offset globalPosition) {
    if (crosshair == Crosshair.none) {
      return false;
    }
    return _crosshairController.show(c, coord, _activeCrosshairs, globalPosition);
  }

  List<Indicator> _resolveActiveCrosshairs() {
    final showX = crosshair == Crosshair.x || crosshair == Crosshair.all;
    final showY = crosshair == Crosshair.y || crosshair == Crosshair.all;
    final custom = indicators;
    if (custom != null) {
      return custom.where((e) => e.axisDim == AxisDim.x ? showX : showY).toList(growable: false);
    }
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
    _clearMenuCache();
    _crosshairController.hide(c);
    if (wasVisible) {
      dispatchAction(const TooltipAction(menu: null));
      final event = TooltipEvent(op: TooltipOp.hide, tooltipId: 'tooltip');
      c.dispatchEvent(event);
      onHide?.call(event);
    }
  }

  void _clearMenuCache() {
    _visibleTarget = null;
    _lastMenu = null;
    _lastContentIndex = null;
    _lastContentGroupKey = null;
    _lastContentTheme = null;
  }

  bool _dispatchMenuIfChanged(TooltipMenu menu) {
    final last = _lastMenu;
    if (last != null) {
      if (last == menu) {
        return false;
      }
      if (menu.toolTip.fixPosition != null && last.contentEquals(menu) && last.sameMarkers(menu)) {
        return false;
      }
    }
    _lastMenu = menu;
    dispatchAction(TooltipAction(menu: menu));
    return true;
  }

  void _dispatchShowEvent(TooltipSelection selection, Offset position, TooltipMenu menu) {
    final event = TooltipEvent(
      op: TooltipOp.show,
      tooltipId: 'tooltip',
      position: position,
      items: menu.itemList,
      anchorPosition: selection.focusGlobal,
    );
    context.dispatchEvent(event);
    onChange?.call(event);
  }

  Object _keyOf(MarkView view, LeafElement element, {Scale? xScale}) {
    final custom = groupKey?.call(view, element);
    if (custom != null) {
      return custom;
    }
    final xKey = _xKeyOf(view, element, xScale: xScale);
    if (xKey != null) {
      return xKey;
    }
    final seriesValue = element.datum.pickSeriesValue().value;
    if (seriesValue is! String || seriesValue.isNotEmpty) {
      return seriesValue;
    }
    return element.id;
  }

  Object? _xKeyOf(MarkView view, LeafElement element, {Scale? xScale}) {
    final datum = element.datum;
    final raw = datum.rowDimData(Dim.x);
    if (raw != null) {
      return raw;
    }
    final x0 = datum.rowDimData(Dim.x0);
    final x1 = datum.rowDimData(Dim.x1);
    if (x0 != null || x1 != null) {
      return (x0, x1);
    }
    final scale = xScale ?? view.scaleOf(view.mark, Dim.x);
    return PositionPicker.pick(datum, scale, isX: true)?.value;
  }
}
