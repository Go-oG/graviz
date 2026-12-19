import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:graviz/graviz.dart';

import 'geo_projection.dart';
import 'geo_view.dart';

/// 地理符号与标签在地图缩放时的尺寸策略
enum GeoScaleMode {
  /// 随世界坐标系线性缩放（放大时同步变粗/变大）
  world,

  /// 保持屏幕像素恒定（专业地图默认表现）
  screen,

  /// 阻尼缩放（按缩放倍数的平方根温和变化）
  dampened,
}

/// 计算缩放后的有效世界坐标尺寸
double resolveGeoScaledSize(double base, double zoom, GeoScaleMode mode) {
  if (base <= 0 ||
      !base.isFinite ||
      zoom <= 0 ||
      !zoom.isFinite ||
      mode == GeoScaleMode.world) {
    return base;
  }
  return switch (mode) {
    GeoScaleMode.world => base,
    GeoScaleMode.screen => base / zoom,
    GeoScaleMode.dampened => base / math.sqrt(zoom),
  };
}

/// 面向地图（CustomCoord / WorldCamera）的漫游交互
///
/// 统一支持：
/// - 二维拖拽平移与惯性滑动（Fling）
/// - 桌面/Web 围绕光标的双向滚轮缩放（修复 SliderWheel 无法缩小的问题）
/// - 移动端双指等比捏合缩放（支持放大与缩小）及同步平移
/// - 双击以指针为中心平滑放大（Shift+双击缩小，达到最大缩放时复位）
/// - 基于地图内容包围盒的平移边界约束，避免地图被拖出可视区
class GeoRoamInteraction extends Interaction {
  final bool enablePan;
  final bool enableZoom;
  final bool enableWheelZoom;
  final bool enableDoubleTapZoom;
  final bool enableFling;
  final double minZoom;
  final double maxZoom;
  final double wheelSensitivity;
  final double doubleTapZoomFactor;
  final Duration doubleTapAnimationDuration;
  final bool constrainBounds;
  final double flingFriction;
  final String? coordId;

  CoordView? _activePanCoord;
  CoordView? _activeZoomCoord;
  double _lastPinchScale = 1.0;
  Offset? _lastPinchFocal;
  _CameraTweenNode? _cameraAnim;
  AnimScheduler? _cameraAnimScheduler;
  Duration? _lastTapTime;
  Offset? _lastTapPos;

  GeoRoamInteraction({
    super.enable,
    this.enablePan = true,
    this.enableZoom = true,
    this.enableWheelZoom = true,
    this.enableDoubleTapZoom = true,
    this.enableFling = true,
    this.minZoom = 0.5,
    this.maxZoom = 64.0,
    this.wheelSensitivity = 0.0015,
    this.doubleTapZoomFactor = 2.0,
    this.doubleTapAnimationDuration = const Duration(milliseconds: 220),
    this.constrainBounds = true,
    this.flingFriction = 0.015,
    this.coordId,
  }) : assert(minZoom > 0 && maxZoom >= minZoom),
       assert(wheelSensitivity > 0),
       assert(doubleTapZoomFactor > 1),
       super(
         events: const [
           TriggerEvent.drag,
           TriggerEvent.zoom,
           TriggerEvent.doubleTap,
           TriggerEvent.tap,
         ],
       );

  @override
  void onDetach(Context context) {
    _stopCameraAnim();
    _activePanCoord = null;
    _activeZoomCoord = null;
    _lastPinchFocal = null;
    super.onDetach(context);
  }

  @override
  bool hitTest(Context c, Offset globalOffset) =>
      _findGeoCoord(c, globalOffset) != null;

  @override
  void onScrollStart(Context c, GestureEvent event) {
    if (!enablePan) return;
    final coord = _findGeoCoord(c, event.position);
    if (coord == null) {
      _activePanCoord = null;
      return;
    }
    _stopCameraAnim();
    coord.stopAllFling();
    _syncCameraLimits(coord);
    _activePanCoord = coord;
  }

  @override
  void onScrollUpdate(Context c, GestureEvent event) {
    final raw = event.rawEvent;
    if (raw is PointerScrollEvent || (raw is PointerMoveEvent && !raw.down)) {
      if (!enableWheelZoom || !enableZoom) return;
      final coord = _findGeoCoord(c, event.position);
      if (coord == null) return;
      _handleWheelZoom(coord, event);
      return;
    }
    if (!enablePan) return;
    final coord = _activePanCoord;
    if (coord == null || coord.isDisposed || event.delta == Offset.zero) return;
    final camera = coord.worldCamera;
    if (camera == null) return;
    _syncCameraLimits(coord);
    camera.batch(() {
      camera.scrollByView(-event.delta);
      _clampCameraScroll(coord, camera);
    });
  }

  @override
  void onScrollEnd(Context c, GestureEvent event) {
    final coord = _activePanCoord;
    _activePanCoord = null;
    if (!enablePan || !enableFling || coord == null || coord.isDisposed) return;
    final camera = coord.worldCamera;
    if (camera == null) return;
    final velocity = event.velocity.pixelsPerSecond;
    if (velocity == Offset.zero) return;

    void startAxisFling(Viewport viewport, double speed) {
      if (speed.abs() < 20) return;
      coord.startFling(speed, (offset, diff) {
        if (coord.isDisposed) return false;
        _syncScrollBounds(coord, camera);
        final changed = viewport.scrollByView(-diff);
        if (changed) {
          coord.repaint(dirty: [coord.selfBox]);
        }
        return changed;
      });
    }

    startAxisFling(camera.x, velocity.dx);
    startAxisFling(camera.y, velocity.dy);
  }

  @override
  void onZoomStart(Context c, GestureEvent event) {
    if (!enableZoom && !enablePan) return;
    final coord = _findGeoCoord(c, event.focalPoint);
    if (coord == null) {
      _activeZoomCoord = null;
      return;
    }
    _stopCameraAnim();
    coord.stopAllFling();
    _syncCameraLimits(coord);
    _activeZoomCoord = coord;
    _lastPinchScale = 1.0;
    _lastPinchFocal = event.focalPoint;
  }

  @override
  void onZoomUpdate(Context c, GestureEvent event) {
    final coord = _activeZoomCoord;
    if (coord == null || coord.isDisposed) return;
    final camera = coord.worldCamera;
    if (camera == null) return;
    final scale = event.scale;
    final scaleDelta = (scale.isFinite && scale > 0 && _lastPinchScale > 0)
        ? scale / _lastPinchScale
        : 1.0;
    final prevFocal = _lastPinchFocal;
    final focalDelta = prevFocal == null
        ? Offset.zero
        : event.focalPoint - prevFocal;
    _lastPinchScale = scale.isFinite && scale > 0 ? scale : _lastPinchScale;
    _lastPinchFocal = event.focalPoint;

    final localFocal = _toViewPoint(coord, event.focalPoint);
    _syncCameraLimits(coord);
    camera.batch(() {
      if (enablePan && focalDelta != Offset.zero) {
        camera.scrollByView(-focalDelta);
      }
      if (enableZoom && (scaleDelta - 1.0).abs() > 1e-6) {
        final targetZoom = (camera.x.zoom * scaleDelta)
            .clamp(minZoom, maxZoom)
            .toDouble();
        camera.zoomAtView(targetZoom, localFocal);
      }
      _clampCameraScroll(coord, camera);
    });
  }

  @override
  void onZoomEnd(Context c) {
    _activeZoomCoord = null;
    _lastPinchScale = 1.0;
    _lastPinchFocal = null;
  }

  @override
  void onTap(Context c, GestureEvent event) {
    if (!enableDoubleTapZoom ||
        !enableZoom ||
        c.gestureDispatcher.config.enableDoubleTap) {
      return;
    }
    final ts = event.rawEvent.timeStamp;
    final lastTs = _lastTapTime;
    final lastPos = _lastTapPos;
    if (lastTs != null &&
        lastPos != null &&
        (ts - lastTs).abs() <= const Duration(milliseconds: 300) &&
        (event.position - lastPos).distanceSquared <= 400) {
      _lastTapTime = null;
      _lastTapPos = null;
      _handleDoubleTap(c, event);
      return;
    }
    _lastTapTime = ts;
    _lastTapPos = event.position;
  }

  @override
  void onDoubleTap(Context c, GestureEvent event) {
    _lastTapTime = null;
    _lastTapPos = null;
    _handleDoubleTap(c, event);
  }

  void _handleDoubleTap(Context c, GestureEvent event) {
    if (!enableDoubleTapZoom || !enableZoom) return;
    final coord = _findGeoCoord(c, event.position);
    if (coord == null || coord.isDisposed) return;
    final camera = coord.worldCamera;
    if (camera == null) return;
    _stopCameraAnim();
    coord.stopAllFling();
    _syncCameraLimits(coord);

    final currentZoom = camera.x.zoom;
    final zoomOut = HardwareKeyboard.instance.isShiftPressed;
    final double targetZoom;
    if (zoomOut) {
      targetZoom = (currentZoom / doubleTapZoomFactor)
          .clamp(minZoom, maxZoom)
          .toDouble();
    } else if (currentZoom >= maxZoom - 1e-4) {
      targetZoom = 1.0.clamp(minZoom, maxZoom).toDouble();
    } else {
      targetZoom = (currentZoom * doubleTapZoomFactor)
          .clamp(minZoom, maxZoom)
          .toDouble();
    }
    if ((targetZoom - currentZoom).abs() <= 1e-6) return;

    final localPoint = _toViewPoint(coord, event.position);
    final anchorWorld = camera.viewToContent(localPoint);
    final targetScroll = _clampScrollOffset(
      coord,
      Offset(
        anchorWorld.dx - localPoint.dx / targetZoom,
        anchorWorld.dy - localPoint.dy / targetZoom,
      ),
      targetZoom,
    );

    if (doubleTapAnimationDuration <= Duration.zero) {
      camera.batch(() {
        camera.x.zoomAtView(targetZoom, localPoint.dx);
        camera.y.zoomAtView(targetZoom, localPoint.dy);
        camera.scrollTo(targetScroll);
      });
      return;
    }

    final startZoom = currentZoom;
    final startScroll = camera.position;
    final anim = _CameraTweenNode(
      duration: doubleTapAnimationDuration,
      onUpdate: (t) {
        if (coord.isDisposed) return false;
        final curved = Curves.easeOutCubic.transform(t);
        final z = lerpDouble(startZoom, targetZoom, curved)!;
        final sx = lerpDouble(startScroll.dx, targetScroll.dx, curved)!;
        final sy = lerpDouble(startScroll.dy, targetScroll.dy, curved)!;
        camera.batch(() {
          camera.x.zoomAtView(z, localPoint.dx);
          camera.y.zoomAtView(z, localPoint.dy);
          camera.scrollTo(_clampScrollOffset(coord, Offset(sx, sy), z));
        });
        return true;
      },
    );
    _cameraAnim = anim;
    _cameraAnimScheduler = c.animScheduler;
    c.animScheduler.addAnimation(anim);
  }

  void _handleWheelZoom(CoordView coord, GestureEvent event) {
    final camera = coord.worldCamera;
    if (camera == null) return;
    final dy = event.delta.dy;
    if (!dy.isFinite || dy == 0) return;
    _stopCameraAnim();
    coord.stopAllFling();
    _syncCameraLimits(coord);

    final factor = math.exp(-dy * wheelSensitivity).clamp(0.25, 4.0);
    final targetZoom = (camera.x.zoom * factor)
        .clamp(minZoom, maxZoom)
        .toDouble();
    if ((targetZoom - camera.x.zoom).abs() <= 1e-6) return;
    final localPoint = _toViewPoint(coord, event.position);
    camera.batch(() {
      camera.zoomAtView(targetZoom, localPoint);
      _clampCameraScroll(coord, camera);
    });
  }

  void _stopCameraAnim() {
    final anim = _cameraAnim;
    final scheduler = _cameraAnimScheduler;
    _cameraAnim = null;
    _cameraAnimScheduler = null;
    if (anim != null) {
      anim.stop();
      scheduler?.removeAnimation(anim);
    }
  }

  void _syncCameraLimits(CoordView coord) {
    final camera = coord.worldCamera;
    if (camera == null) return;
    final x = camera.x;
    final y = camera.y;
    if (x is InfiniteViewport) {
      x.setZoomBounds(minZoom, maxZoom);
    }
    if (y is InfiniteViewport) {
      y.setZoomBounds(minZoom, maxZoom);
    }
    _syncScrollBounds(coord, camera);
  }

  void _syncScrollBounds(CoordView coord, WorldCamera camera) {
    final x = camera.x;
    final y = camera.y;
    if (x is! InfiniteViewport || y is! InfiniteViewport) return;
    if (!constrainBounds) {
      x.setScrollBounds(
        minScroll: double.negativeInfinity,
        maxScroll: double.infinity,
      );
      y.setScrollBounds(
        minScroll: double.negativeInfinity,
        maxScroll: double.infinity,
      );
      return;
    }
    final bounds = _geoBoundsOf(coord);
    if (bounds == null || !bounds.isFinite) return;
    final halfW = x.viewSize / (2 * x.zoom);
    final halfH = y.viewSize / (2 * y.zoom);
    x.setScrollBounds(
      minScroll: bounds.left - halfW,
      maxScroll: bounds.right - halfW,
    );
    y.setScrollBounds(
      minScroll: bounds.top - halfH,
      maxScroll: bounds.bottom - halfH,
    );
  }

  void _clampCameraScroll(CoordView coord, WorldCamera camera) {
    if (!constrainBounds) return;
    _syncScrollBounds(coord, camera);
  }

  Offset _clampScrollOffset(CoordView coord, Offset scroll, double zoom) {
    if (!constrainBounds) return scroll;
    final bounds = _geoBoundsOf(coord);
    if (bounds == null || !bounds.isFinite) return scroll;
    final halfW = coord.xViewPort.viewSize / (2 * zoom);
    final halfH = coord.yViewPort.viewSize / (2 * zoom);
    return Offset(
      scroll.dx.clamp(bounds.left - halfW, bounds.right - halfW).toDouble(),
      scroll.dy.clamp(bounds.top - halfH, bounds.bottom - halfH).toDouble(),
    );
  }

  Rect? _geoBoundsOf(CoordView coord) {
    Rect? union;
    for (final view in coord.markViews.whereType<GeoView>()) {
      final b = view.contentBounds;
      if (b != null && b.isFinite && !b.isEmpty) {
        union = union?.expandToInclude(b) ?? b;
      }
    }
    return union ?? (coord.hasSize ? coord.selfBox : null);
  }

  Offset _toViewPoint(CoordView coord, Offset globalPoint) {
    final coordLocal = coord.globalToLocal(globalPoint, includeScroll: false);
    final viewLocal = coord.coordLocalToViewLocal(coordLocal);
    return Offset(
      viewLocal.dx.clamp(0.0, coord.xViewPort.viewSize),
      viewLocal.dy.clamp(0.0, coord.yViewPort.viewSize),
    );
  }

  CoordView? _findGeoCoord(Context c, Offset globalOffset) {
    final coords = searchCoords(c, globalOffset);
    for (var i = coords.length - 1; i >= 0; i--) {
      final coord = coords[i];
      if (coordId != null && coord.id != coordId) continue;
      if (coord.worldCamera == null) continue;
      if (coord.markViews.any((v) => v is GeoView)) return coord;
    }
    return null;
  }
}

/// 面向正射等球面投影的拖拽转球交互，通过动态更新球面旋转角 `[lambda, phi, gamma]` 实现交互旋转
class GeoGlobeRotateInteraction extends Interaction {
  final double sensitivity;
  final double minPhi;
  final double maxPhi;
  final String? coordId;
  final void Function(List<double> rotate)? onRotate;

  CoordView? _activeCoord;

  GeoGlobeRotateInteraction({
    super.enable,
    this.sensitivity = 0.35,
    this.minPhi = -85,
    this.maxPhi = 85,
    this.coordId,
    this.onRotate,
  }) : assert(sensitivity > 0),
       super(events: const [TriggerEvent.drag]);

  @override
  bool hitTest(Context c, Offset globalOffset) =>
      _findGlobeCoord(c, globalOffset) != null;

  @override
  void onScrollStart(Context c, GestureEvent event) {
    _activeCoord = _findGlobeCoord(c, event.position);
  }

  @override
  void onScrollUpdate(Context c, GestureEvent event) {
    if (event.rawEvent is PointerScrollEvent) return;
    final coord = _activeCoord;
    if (coord == null || coord.isDisposed || event.delta == Offset.zero) return;
    final geoViews = coord.markViews.whereType<GeoView>().toList(
      growable: false,
    );
    if (geoViews.isEmpty) return;

    final current = geoViews.first.effectiveRotate;
    final nextLambda =
        ((current[0] + event.delta.dx * sensitivity + 180) % 360) - 180;
    final nextPhi = (current[1] - event.delta.dy * sensitivity)
        .clamp(minPhi, maxPhi)
        .toDouble();
    final next = <double>[
      nextLambda,
      nextPhi,
      current.length > 2 ? current[2] : 0.0,
    ];

    for (final view in geoViews) {
      view.setRuntimeRotate(next);
    }
    onRotate?.call(List<double>.unmodifiable(next));
  }

  @override
  void onScrollEnd(Context c, GestureEvent event) {
    _activeCoord = null;
  }

  CoordView? _findGlobeCoord(Context c, Offset globalOffset) {
    final coords = searchCoords(c, globalOffset);
    for (var i = coords.length - 1; i >= 0; i--) {
      final coord = coords[i];
      if (coordId != null && coord.id != coordId) continue;
      final views = coord.markViews.whereType<GeoView>();
      if (views.any(
        (v) => v.mark.projection.type != GeoProjectionType.identity,
      )) {
        return coord;
      }
    }
    return null;
  }
}

final class _CameraTweenNode extends BaseAnimNode {
  final Duration duration;
  final bool Function(double t) onUpdate;

  _CameraTweenNode({required this.duration, required this.onUpdate});

  @override
  AnimFrameResult onFrame(int beginMicros, int nowMicros, int deltaMicros) {
    final total = duration.inMicroseconds;
    final t = total <= 0
        ? 1.0
        : ((nowMicros - beginMicros) / total).clamp(0.0, 1.0);
    final keep = onUpdate(t);
    if (!keep || t >= 1.0) {
      return AnimFrameResult.completed;
    }
    return AnimFrameResult.repaint;
  }
}
