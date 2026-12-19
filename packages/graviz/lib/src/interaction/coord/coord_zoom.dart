import 'dart:ui';

import 'package:flutter/scheduler.dart';
import 'package:graviz/graviz.dart';

/// 每个视觉轴实际绘制的倍率和刻度间距。时间轴返回 Duration，数值轴返回 num。
typedef CoordZoomChange = ({Coord coord, AxisDim axis, double factor, Object? interval});

class CoordZoomInteraction extends Interaction {
  final bool enableX;
  final bool enableY;
  final bool allowLessOne;

  /// 显式限制手势和程序缩放。未指定时，zoomTo 可扩大初始视口上限。
  final double? maxZoom;
  final void Function(CoordZoomChange change)? onZoomChange;
  final ViewportStateStore _limits = ViewportStateStore();
  final _last = <(CoordView, AxisDim), CoordZoomChange>{};

  late final _zoomCoalescer = createFrameCoalescer<GestureEvent>(
    callback: (event) {
      final coord = _activeCoord;
      if (coord == null || coord.isDisposed) {
        return;
      }
      _applyZoomToCoord(coord, event);
    },
  );
  CoordView? _activeCoord;
  double _lastScale = 1;

  CoordZoomInteraction({
    super.enable,
    this.enableX = true,
    this.enableY = false,
    this.allowLessOne = false,
    this.maxZoom,
    this.onZoomChange,
  }) : assert(maxZoom == null || maxZoom >= 1),
       super(events: const [TriggerEvent.zoom]);

  Iterable<AxisDim> get _axes => [if (enableX) AxisDim.x, if (enableY) AxisDim.y];

  @override
  void onInit(Context context) {
    super.onInit(context);
    if (maxZoom == null && onZoomChange == null) return;
    if (enable) _configureLimits(context);
    addDispose(
      context.listenerEvent<LifecycleEvent>((event) {
        if (!enable || event.type != LifecycleType.afterRender) return;
        _configureLimits(context);
        if (onZoomChange == null) return;
        _last.removeWhere((key, _) => key.$1.isDisposed);
        for (final view in context.viewManager.coordViews) {
          for (final dim in _axes) {
            final axis = view.axisViewList.where((a) => a.axisDim == dim).firstOrNull;
            final ticks = axis?.splitLineMap.keys;
            Object? interval;
            if (ticks != null && ticks.length >= 2) {
              final a = ticks.first.value;
              final b = ticks.elementAt(1).value;
              if (a is num && b is num) interval = (b - a).abs();
              if (a is DateTime && b is DateTime) interval = b.difference(a).abs();
            }
            final key = (view, dim);
            final change = (coord: view.coord, axis: dim, factor: view.viewportOf(dim).zoom, interval: interval);
            if (_last[key] == change) continue;
            _last[key] = change;
            SchedulerBinding.instance.addPostFrameCallback((_) {
              if (enable && identical(contextOrNull, context) && _last[key] == change) onZoomChange!(change);
            });
          }
        }
      }),
    );
  }

  void _configureLimits(Context c) {
    final limit = maxZoom;
    if (limit == null) return;
    _limits.pruneDisposed();
    for (final view in c.viewManager.coordViews) {
      for (final dim in _axes) {
        final vp = view.viewportOf(dim);
        if (_limits.contains(view, dim)) continue;
        _limits.recordOnce(view, dim, vp, appliedMaxZoom: limit);
        vp.setMaxZoom(limit);
      }
    }
  }

  void _releaseLimits() {
    _limits.forEach((view, dim, snapshot) {
      final vp = view.viewportOf(dim);
      if (vp.maxZoom == snapshot.appliedMaxZoom) vp.setMaxZoom(snapshot.maxZoom);
    });
    _limits.clear();
    _last.clear();
  }

  /// 围绕各视口中心设置绝对倍率，与手势共用缩放范围。
  void zoomTo(double factor) {
    if (!factor.isFinite || factor <= 0) return;
    final zoom = _boundZoom(factor);
    _changeZoom((view, dim) {
      final vp = view.viewportOf(dim);
      if (maxZoom == null && zoom > vp.maxZoom) {
        _limits.recordAppliedMaxZoom(view, dim, vp, zoom);
        vp.setMaxZoom(zoom);
      }
      vp.zoomAtView(zoom);
    });
  }

  void resetZoom() => _changeZoom((view, dim) => view.viewportOf(dim).reset());

  void _changeZoom(void Function(CoordView, AxisDim) apply) {
    final c = contextOrNull;
    if (!enable || c == null || c.isDisposed) return;
    _zoomCoalescer.cancel();
    _clearState();
    _configureLimits(c);
    for (final view in c.viewManager.coordViews) {
      view.stopAllFling();
      view.viewport.batch(() {
        for (final dim in _axes) {
          apply(view, dim);
        }
      });
    }
  }

  @override
  void onEnableChanged(bool enabled) {
    if (enabled) {
      _configureLimits(context);
    } else {
      onDeactivate(contextOrNull);
    }
  }

  @override
  void onDeactivate(Context? context) {
    _clearState();
    _releaseLimits();
  }

  @override
  bool hitTest(Context c, Offset globalOffset) => findTopCoord(c, globalOffset) != null;

  @override
  void onZoomStart(Context c, GestureEvent event) {
    _zoomCoalescer.cancel();
    final coord = findTopCoord(c, event.focalPoint);
    if (coord == null) {
      _clearState();
      return;
    }
    coord.stopAllFling();
    _activeCoord = coord;
    _lastScale = 1;
  }

  @override
  void onZoomUpdate(Context c, GestureEvent event) {
    if (_activeCoord == null || _activeCoord!.isDisposed) {
      return;
    }
    _zoomCoalescer.call(event);
  }

  @override
  void onZoomEnd(Context c) {
    _zoomCoalescer.flush();
    _clearState();
  }

  void _clearState() {
    _activeCoord = null;
    _lastScale = 1;
  }

  void _applyZoomToCoord(CoordView coord, GestureEvent event) {
    final coordLocal = coord.globalToLocal(event.focalPoint, includeScroll: false);
    final viewLocal = coord.coordLocalToViewLocal(coordLocal);
    final xMax = coord.xViewPort.viewSize > 0 ? coord.xViewPort.viewSize : 0.0;
    final yMax = coord.yViewPort.viewSize > 0 ? coord.yViewPort.viewSize : 0.0;
    final localPoint = Offset(
      viewLocal.dx.isFinite ? viewLocal.dx.clamp(0.0, xMax) : 0.0,
      viewLocal.dy.isFinite ? viewLocal.dy.clamp(0.0, yMax) : 0.0,
    );
    final scaleDelta = _resolveScaleDelta(event);
    if (scaleDelta == 1) {
      return;
    }
    final x = enableX ? _clampAxisDelta(coord.xViewPort, scaleDelta) : 1.0;
    final y = enableY ? _clampAxisDelta(coord.yViewPort, scaleDelta) : 1.0;
    if (x == 1.0 && y == 1.0) {
      return;
    }
    dispatchAction(CoordZoomAction(coord: coord.coord, scaleXDelta: x, scaleYDelta: y, localPoint: localPoint));
  }

  double _boundZoom(double zoom) {
    if (!allowLessOne && zoom < 1) return 1;
    final limit = maxZoom;
    return limit != null && zoom > limit ? limit : zoom;
  }

  double _clampAxisDelta(Viewport viewport, double delta) {
    if (viewport.zoom <= 0) return 1;
    return _boundZoom(viewport.zoom * delta) / viewport.zoom;
  }

  double _resolveScaleDelta(GestureEvent event) {
    final scale = event.scale;
    if (!scale.isFinite || scale <= 0) {
      return 1;
    }
    final delta = scale / _lastScale;
    _lastScale = scale;
    if (!delta.isFinite || delta <= 0) {
      return 1;
    }
    return delta;
  }
}
