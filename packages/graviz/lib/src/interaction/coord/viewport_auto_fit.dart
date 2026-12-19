import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals, mapEquals;
import 'package:graviz/graviz.dart';

/// 依据可见数据重算笛卡尔坐标系的数值轴。滑块、滚轮、拖动及程序缩放共用视口。
/// 默认按坐标系内每条独立比例尺分别计算，共享比例尺合并各图层范围。
/// 恢复完整视口、没有命中或禁用时恢复原比例尺配置。
class ViewportAutoFitInteraction extends Interaction {
  final AxisDim source;
  final AxisDim target;
  final Coord? coord;
  final List<Mark> marks;

  /// 数值范围两端额外留白的比例。
  final double padding;

  /// 按目标轴的数据单位指定最小留白，例如单个交易日也保留上下各 4 元。
  final double minPadding;

  /// 通过缩放目标视口保留原始刻度，适用于固定数据域。独立轴更适合默认的比例尺模式。
  final bool useViewport;

  /// 渲染时排除源轴选区外的数据，折线和面积在可见数据点处终止。
  final bool filterOutside;

  ViewportAutoFitInteraction({
    this.source = AxisDim.x,
    this.target = AxisDim.y,
    this.coord,
    this.marks = const [],
    this.padding = 0,
    this.minPadding = 0,
    this.useViewport = false,
    this.filterOutside = false,
    super.enable,
  }) : assert(source != target),
       assert(minPadding.isFinite && minPadding >= 0),
       assert(padding.isFinite && padding >= 0),
       super(events: const []);

  List<Object?>? _last;
  Map<Mark, NormalizedRange> _windows = const {};
  final ViewportStateStore _previous = ViewportStateStore();

  @override
  void onInit(Context context) {
    super.onInit(context);
    listenEvent<SetFilterEvent>(context, (event) {
      if (event.filterId != this) _last = null;
    }, guardEnabled: false);
    listenEvent<ClearFilter>(context, (event) {
      if (event.filterId != this) _last = null;
    }, guardEnabled: false);
    listenAfterRender(context, () => _fit(context));
  }

  void _fit(Context c) {
    final layers = <MarkView>[];
    final signature = <Object?>[];
    for (final view in c.viewManager.coordViews) {
      if (view is! GridCoordView || !view.hasSize || (coord != null && view.coord != coord)) continue;
      final viewport = view.dataViewportOf(source);
      if (viewport.viewSize <= 0 || viewport.zoom <= 1) continue;
      signature.add((view, viewport.dataRange));
      for (final layer in view.markViews) {
        if (marks.isNotEmpty && !marks.contains(layer.mark)) continue;
        final binding = target.isX ? layer.xBinding : layer.yBinding;
        if (binding == null || c.scaleManager.getBy(binding) is! ContinuousScale<num, num>) continue;
        final frame = c.dataManager.markDataMap[layer.mark];
        signature.add((layer, frame?.version, frame?.rowDatas, c.scaleOf(layer.mark, source.isX ? Dim.x : Dim.y)));
        layers.add(layer);
      }
    }
    if (listEquals(_last, signature)) return;
    _last = signature;

    final windows = <Mark, NormalizedRange>{};
    for (final layer in layers) {
      final view = layer.coord;
      final range = const BrushSelectionMapper().selectionOf(
        c,
        view,
        InteractionUtil.plotGlobalRect(view),
        view: layer,
      );
      windows[layer.mark] = source.isX ? range.domainX : range.domainY;
    }
    if (filterOutside && !mapEquals(_windows, windows)) {
      _windows = windows;
      if (windows.isEmpty) {
        dispatchAction(ClearFilterAction(filterId: this));
      } else {
        dispatchAction(
          SetFilterAction(
            filterId: this,
            marks: windows.keys,
            filter: (_, mark, datum) => _overlaps(datum, windows[mark]!),
          ),
        );
      }
    }

    final domains = <String, (double, double)>{};
    for (final layer in layers) {
      final binding = (target.isX ? layer.xBinding : layer.yBinding)!;
      final key = c.scaleManager.keyOf(binding);
      if (key == null) continue;
      final visible = windows[layer.mark]!;
      var low = domains[key]?.$1 ?? double.infinity;
      var high = domains[key]?.$2 ?? double.negativeInfinity;
      for (final datum in c.dataManager.markDatums(layer.mark)) {
        if (!filterOutside && !_overlaps(datum, visible)) continue;
        for (final value in datum.rowData.resolvePosValues(target.isX)) {
          if (value is! num || !value.isFinite) continue;
          low = math.min(low, value.toDouble());
          high = math.max(high, value.toDouble());
        }
      }
      if (low <= high) domains[key] = (low, high);
    }
    if (padding > 0 || minPadding > 0) {
      domains.updateAll((_, bounds) {
        final extra = math.max(minPadding, (bounds.$2 - bounds.$1) * padding);
        return (bounds.$1 - extra, bounds.$2 + extra);
      });
    }
    if (useViewport) {
      _zoomToDomains(c, layers, domains);
    } else {
      unawaited(c.dataManager.setViewportDomains(this, domains));
    }
  }

  void _zoomToDomains(Context c, List<MarkView> layers, Map<String, (double, double)> domains) {
    // 同一坐标系共享视口，合并各目标轴映射到画布后的范围。
    final ranges = <CoordView, NormalizedRange>{};
    for (final layer in layers) {
      final binding = (target.isX ? layer.xBinding : layer.yBinding)!;
      final bounds = domains[c.scaleManager.keyOf(binding)];
      final scale = c.scaleManager.getBy(binding);
      if (bounds == null || scale is! ContinuousScale<num, num>) continue;
      final a = scale.map(bounds.$1)?.toDouble();
      final b = scale.map(bounds.$2)?.toDouble();
      if (a == null || b == null || !a.isFinite || !b.isFinite) continue;
      final view = layer.coord;
      final flip = view.visualAxisOfBinding(binding) == AxisDim.y;
      final start = (flip ? 1 - math.max(a, b) : math.min(a, b)).clamp(0.0, 1.0).toDouble();
      final end = (flip ? 1 - math.min(a, b) : math.max(a, b)).clamp(0.0, 1.0).toDouble();
      final old = ranges[view];
      ranges[view] = NormalizedRange.of(
        math.min(start, old?.start.value ?? start),
        math.max(end, old?.end.value ?? end),
      );
    }
    ranges.removeWhere((view, range) => view.dataViewportOf(target).near(range.start.value, range.end.value));
    _restoreViewports(except: ranges.keys.toSet());
    for (final entry in ranges.entries) {
      final view = entry.key;
      final viewport = view.dataViewportOf(target);
      _previous.recordOnce(view, target, viewport);
      dispatchAction(
        CoordZoomToRangeAction(
          coord: view.coord,
          direction: view.visualAxisOf(target),
          range: entry.value,
          expandMaxZoom: true,
        ),
      );
    }
  }

  void _restoreViewports({Set<CoordView> except = const {}}) {
    _previous.removeWhere((view, axes) {
      if (view.isDisposed) return true;
      if (except.contains(view)) return false;
      final previous = axes[target];
      if (previous == null) return true;
      final viewport = view.dataViewportOf(target);
      view.viewport.batch(() {
        viewport.setMaxZoom(previous.maxZoom);
        viewport.zoomToRange(previous.dataRange);
      });
      return true;
    });
  }

  void _reset(Context c) {
    if (_windows.isNotEmpty) {
      dispatchAction(ClearFilterAction(filterId: this));
    }
    _windows = const {};
    if (useViewport) {
      _restoreViewports();
    } else {
      unawaited(c.dataManager.setViewportDomains(this, {}));
    }
  }

  // 区间或分类带只有边界相接时不算可见，单点则包含两端。
  bool _overlaps(Datum datum, NormalizedRange range) {
    final positions = source.isX ? datum.xList : datum.yList;
    var low = double.infinity;
    var high = double.negativeInfinity;
    for (final p in positions) {
      final a = p.band?.start.value ?? p.pos.value;
      final b = p.band?.end.value ?? p.pos.value;
      low = math.min(low, math.min(a, b));
      high = math.max(high, math.max(a, b));
    }
    final start = range.minValue.value;
    final end = range.maxValue.value;
    return low == high ? low >= start && low <= end : high > start && low < end;
  }

  @override
  void onEnableChanged(bool enabled) {
    _last = null;
    if (enabled) {
      _fit(context);
    } else {
      _reset(context);
    }
  }

  @override
  void onDetach(Context context) {
    _last = null;
    if (!context.isDisposed) _reset(context);
    _previous.clear();
    _windows = const {};
    super.onDetach(context);
  }
}
