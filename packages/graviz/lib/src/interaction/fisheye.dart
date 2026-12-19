import 'dart:ui';

import 'package:collection/collection.dart';
import 'package:graviz/graviz.dart';

class FisheyeInteraction extends Interaction {
  /// 每帧合并悬停更新后重算 Mark 布局，适用于尺寸也随焦点变化的布局。
  final bool forceLayout;
  final FisheyeScale xFisheye;
  final FisheyeScale yFisheye;

  FisheyeInteraction({FisheyeScale? xFisheye, FisheyeScale? yFisheye, this.forceLayout = false, super.enable = true})
    : xFisheye = xFisheye ?? FisheyeScale(),
      yFisheye = yFisheye ?? FisheyeScale(),
      super(events: [TriggerEvent.hover]);

  FisheyeScale? _x;
  FisheyeScale? _y;
  CoordView? _coordView;
  FisheyeTransform? _transform;
  bool _ownsTransform = false;
  double? _initialXFocus;
  double? _initialYFocus;
  late final _hoverCoalescer = createFrameCoalescer<(Context, Offset)>(
    callback: (payload) => _updateFocus(payload.$1, payload.$2),
  );

  @override
  void onInit(Context context) {
    super.onInit(context);
    final coordView = context.viewManager.coordView;
    if (coordView != null) {
      _bindCoord(coordView);
    }
  }

  void _bindCoord(CoordView coordView) {
    final ft = coordView.coord.transform.firstWhereOrNull((e) => e is FisheyeTransform) as FisheyeTransform?;
    if (ft != null) {
      _x = ft.fisheyeX;
      _y = ft.fisheyeY;
      _coordView = coordView;
      _transform = ft;
      _ownsTransform = false;
      _initialXFocus = ft.fisheyeX.focus;
      _initialYFocus = ft.fisheyeY.focus;
      return;
    }

    _x = xFisheye;
    _y = yFisheye;
    _coordView = coordView;
    _transform = null;
    _ownsTransform = false;
    _initialXFocus = xFisheye.focus;
    _initialYFocus = yFisheye.focus;
  }

  @override
  void onEnableChanged(bool enabled) {
    if (!enabled) {
      _clearFocus();
    }
  }

  @override
  void onDetach(Context context) {
    _restoreFocus();
    _removeOwnedTransform();
    _coordView = null;
    _transform = null;
    _ownsTransform = false;
    _x = null;
    _y = null;
    super.onDetach(context);
  }

  @override
  void onHoverStart(Context c, GestureEvent event) {
    _hoverCoalescer.call((c, event.position));
  }

  @override
  void onHoverUpdate(Context c, GestureEvent event) {
    _hoverCoalescer.call((c, event.position));
  }

  @override
  void onHoverEnd(Context c, GestureEvent event) {
    _hoverCoalescer.cancel();
    _clearFocus();
  }

  void _updateFocus(Context c, Offset globalOffset) {
    final coord = findTopCoord(c, globalOffset, useContainerBox: true);
    if (coord == null || !enable) {
      _clearFocus();
      return;
    }
    if (!identical(coord, _coordView)) {
      _clearFocus();
      _bindCoord(coord);
    }
    final added = _ensureTransform(coord);

    final local = coord.globalToLocal(globalOffset, includeScroll: false);
    final plotLocal = local - coord.windowBox.topLeft;
    final focusX = coord.xViewPort.normalizeOf(plotLocal.dx, includeScroll: true);
    final focusY = coord.yViewPort.normalizeOf(plotLocal.dy, includeScroll: true);
    final focus = coord.dataPositionOfVisual(NormalizedOffset.of(focusX, focusY));
    if (_setFocus(focus.dx.value, focus.dy.value) || added) {
      _applyTransformUpdate(coord);
    }
  }

  void _clearFocus() {
    final coord = _coordView;
    final changed = _restoreFocus();
    final removed = _removeOwnedTransform();
    if ((changed || removed) && coord != null && !coord.isDisposed) {
      _applyTransformUpdate(coord);
    }
  }

  bool _restoreFocus() {
    final initialX = _initialXFocus;
    final initialY = _initialYFocus;
    if (initialX == null || initialY == null) {
      return false;
    }
    return _setFocus(initialX, initialY);
  }

  bool _ensureTransform(CoordView coord) {
    final transform = _transform;
    if (transform != null) {
      if (!_ownsTransform || coord.coord.transform.contains(transform)) {
        return false;
      }
      coord.coord.transform = List<CoordTransform>.from(coord.coord.transform)..add(transform);
      return true;
    }

    final nextTransform = FisheyeTransform(fisheyeX: xFisheye, fisheyeY: yFisheye);
    _transform = nextTransform;
    _ownsTransform = true;
    _x = xFisheye;
    _y = yFisheye;
    _initialXFocus ??= xFisheye.focus;
    _initialYFocus ??= yFisheye.focus;
    coord.coord.transform = List<CoordTransform>.from(coord.coord.transform)..add(nextTransform);
    return true;
  }

  bool _removeOwnedTransform() {
    final coord = _coordView;
    final transform = _transform;
    if (!_ownsTransform || coord == null || transform == null) {
      return false;
    }
    if (!coord.coord.transform.contains(transform)) {
      return false;
    }
    coord.coord.transform = List<CoordTransform>.from(coord.coord.transform)..remove(transform);
    return true;
  }

  bool _setFocus(double x, double y) {
    final fx = _x;
    final fy = _y;
    if (fx == null || fy == null) {
      return false;
    }
    final nextX = x.clamp(0.0, 1.0);
    final nextY = y.clamp(0.0, 1.0);
    final changed = fx.focus != nextX || fy.focus != nextY;
    if (!changed) {
      return false;
    }
    fx.setFocus(nextX);
    fy.setFocus(nextY);
    return true;
  }

  void _applyTransformUpdate(CoordView coord) {
    // CoordTransform 在布局阶段参与像素投影，必须触发 coordZoom 布局使图形与坐标轴同步重算
    coord.requestLayout(forceLayout ? LayoutReason.forceLayout : LayoutReason.coordZoom);
  }
}
