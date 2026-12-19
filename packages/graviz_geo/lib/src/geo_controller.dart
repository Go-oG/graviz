import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:geotypes/geotypes.dart' as gt;
import 'package:graviz/graviz.dart';

import 'geo_parser.dart';
import 'geo_path_builder.dart';
import 'geo_projection.dart';
import 'geo_view.dart';

/// 地图运行时控制器：提供经纬度/屏幕坐标双向换算、视口地理边界查询与相机平滑聚焦定位
final class GeoController implements Disposable {
  final ChartController chartController;
  final String? coordId;

  _GeoCameraAnimNode? _activeAnim;
  AnimScheduler? _scheduler;

  GeoController(this.chartController, {this.coordId});

  CoordView? get _coordView {
    final context = chartController.context;
    if (context == null || context.isDisposed) return null;
    for (final coord in context.viewManager.coordViews) {
      if (coordId != null && coord.id != coordId) continue;
      if (coord.markViews.any((v) => v is GeoView)) return coord;
    }
    return null;
  }

  GeoView? get _geoView {
    final coord = _coordView;
    if (coord == null) return null;
    GeoView? fallback;
    for (final view in coord.markViews.whereType<GeoView>()) {
      if (view.fittedBuilder != null) return view;
      fallback ??= view;
    }
    return fallback;
  }

  /// 当前相机缩放倍数
  double get zoom => _coordView?.worldCamera?.scale.dx ?? 1.0;

  /// 当前相机内容滚动起点
  Offset get cameraPosition => _coordView?.worldCamera?.position ?? Offset.zero;

  /// 当前生效且已完成适配的投影配置
  GeoProjection? get resolvedProjection => _geoView?.resolvedProjection;

  /// 将经纬度投影到地图内容坐标（不含相机缩放平移）
  Offset? project(gt.Position position) {
    final projected = _geoView?.fittedBuilder?.project(position);
    if (projected == null || !projected.dx.isFinite || !projected.dy.isFinite) {
      return null;
    }
    return projected;
  }

  /// 使用与路径一致的裁剪规则投影经纬度，不可见时返回 null
  Offset? projectVisible(gt.Position position) =>
      _geoView?.fittedBuilder?.projectVisible(position);

  /// 将经纬度投影到当前图表组件本地屏幕坐标（已叠加相机平移与缩放）
  Offset? projectToScreen(gt.Position position) {
    final view = _geoView;
    final content = project(position);
    if (view == null || content == null) return null;
    return view.localToGlobal(content, includeScroll: true);
  }

  /// 将内容坐标反算为经纬度
  gt.Position? unproject(Offset contentPoint) =>
      _geoView?.fittedBuilder?.unproject(contentPoint);

  /// 将图表组件本地屏幕坐标（如手势 position）反算为经纬度
  gt.Position? screenToGeo(Offset chartPoint) {
    final view = _geoView;
    final builder = view?.fittedBuilder;
    if (view == null || builder == null) return null;
    final content = view.globalToLocal(chartPoint, includeScroll: true);
    return builder.unproject(content);
  }

  /// 估算当前可视视口对应的地理经纬度包围盒
  GeoBounds? get visibleGeoBounds {
    final coord = _coordView;
    final builder = _geoView?.fittedBuilder;
    if (coord == null || builder == null) return null;
    final rect = coord.visibleContentRect;
    if (!rect.isFinite || rect.isEmpty) return null;
    var minLng = double.infinity;
    var minLat = double.infinity;
    var maxLng = double.negativeInfinity;
    var maxLat = double.negativeInfinity;
    for (final sample in [
      rect.topLeft,
      rect.topCenter,
      rect.topRight,
      rect.centerLeft,
      rect.center,
      rect.centerRight,
      rect.bottomLeft,
      rect.bottomCenter,
      rect.bottomRight,
    ]) {
      final pos = builder.unproject(sample);
      if (pos == null) continue;
      final lng = pos.lng.toDouble();
      final lat = pos.lat.toDouble();
      if (!lng.isFinite || !lat.isFinite) continue;
      if (lng < minLng) minLng = lng;
      if (lng > maxLng) maxLng = lng;
      if (lat < minLat) minLat = lat;
      if (lat > maxLat) maxLat = lat;
    }
    if (!minLng.isFinite) return null;
    return GeoBounds(
      minLng: minLng,
      minLat: minLat,
      maxLng: maxLng,
      maxLat: maxLat,
    );
  }

  /// 将相机平滑飞行并居中到指定经纬度
  bool flyTo(
    gt.Position target, {
    double? zoom,
    Duration duration = const Duration(milliseconds: 350),
  }) {
    final coord = _coordView;
    final camera = coord?.worldCamera;
    final world = project(target);
    if (coord == null || camera == null || world == null) return false;

    final targetZoom = _resolveTargetZoom(camera, zoom ?? camera.x.zoom);
    final targetScroll = Offset(
      world.dx - camera.x.viewSize / (2 * targetZoom),
      world.dy - camera.y.viewSize / (2 * targetZoom),
    );
    return _animateCamera(coord, camera, targetZoom, targetScroll, duration);
  }

  /// 将相机平滑聚焦到指定内容坐标矩形
  bool fitBounds(
    Rect contentRect, {
    EdgeInsets padding = const EdgeInsets.all(24),
    Duration duration = const Duration(milliseconds: 350),
    double? maxZoom,
  }) {
    final coord = _coordView;
    final camera = coord?.worldCamera;
    if (coord == null || camera == null || !contentRect.isFinite) return false;

    final availW = math.max(1.0, camera.x.viewSize - padding.horizontal);
    final availH = math.max(1.0, camera.y.viewSize - padding.vertical);
    final rawZoom = (contentRect.width <= 0 && contentRect.height <= 0)
        ? (maxZoom ?? camera.x.maxZoom)
        : math.min(
            contentRect.width <= 0
                ? double.infinity
                : availW / contentRect.width,
            contentRect.height <= 0
                ? double.infinity
                : availH / contentRect.height,
          );
    final upper = maxZoom == null
        ? camera.x.maxZoom
        : math.min(maxZoom, camera.x.maxZoom);
    final targetZoom = _resolveTargetZoom(camera, rawZoom, maxOverride: upper);

    final viewCenterX = padding.left + availW / 2;
    final viewCenterY = padding.top + availH / 2;
    final targetScroll = Offset(
      contentRect.center.dx - viewCenterX / targetZoom,
      contentRect.center.dy - viewCenterY / targetZoom,
    );
    return _animateCamera(coord, camera, targetZoom, targetScroll, duration);
  }

  /// 将相机平滑聚焦到指定地理要素（点击省份/区域下钻聚焦）
  bool fitFeature(
    GeoFeature feature, {
    EdgeInsets padding = const EdgeInsets.all(24),
    Duration duration = const Duration(milliseconds: 350),
    double? maxZoom,
  }) {
    final coord = _coordView;
    if (coord == null) return false;
    // 优先直接从已渲染节点复用包围盒，O(1) 避免重复投影
    for (final view in coord.markViews.whereType<GeoView>()) {
      for (final element in view.getAllElements()) {
        if (element is LeafElement &&
            identical(element.datum.origin, feature)) {
          final rect = element.boundary.asRect;
          if (rect.isFinite && !rect.isEmpty) {
            return fitBounds(
              rect,
              padding: padding,
              duration: duration,
              maxZoom: maxZoom,
            );
          }
        }
      }
    }
    final builder = _geoView?.fittedBuilder;
    if (builder == null) return false;
    final rect = builder.buildFeature(feature).getBounds();
    if (!rect.isFinite || rect.isEmpty) return false;
    return fitBounds(
      rect,
      padding: padding,
      duration: duration,
      maxZoom: maxZoom,
    );
  }

  /// 平滑复位相机到初始视角（zoom=1, scroll=0）
  bool resetCamera({Duration duration = const Duration(milliseconds: 250)}) {
    final coord = _coordView;
    final camera = coord?.worldCamera;
    if (coord == null || camera == null) return false;
    return _animateCamera(coord, camera, 1.0, Offset.zero, duration);
  }

  double _resolveTargetZoom(
    WorldCamera camera,
    double desired, {
    double? maxOverride,
  }) {
    final upper = maxOverride ?? camera.x.maxZoom;
    final lower = math.min(camera.x.minZoom, upper);
    return desired.clamp(lower, upper).toDouble();
  }

  bool _animateCamera(
    CoordView coord,
    WorldCamera camera,
    double targetZoom,
    Offset targetScroll,
    Duration duration,
  ) {
    _stopAnim();
    coord.stopAllFling();

    void apply(double z, Offset scroll) {
      camera.batch(() {
        final x = camera.x;
        final y = camera.y;
        if (x is InfiniteViewport && z > x.maxZoom) {
          x.setMaxZoom(z);
        } else if (x is InfiniteViewport && z < x.minZoom) {
          x.setMinZoom(z);
        }
        if (y is InfiniteViewport && z > y.maxZoom) {
          y.setMaxZoom(z);
        } else if (y is InfiniteViewport && z < y.minZoom) {
          y.setMinZoom(z);
        }
        camera.zoomAtView(z);
        camera.scrollTo(scroll);
      });
    }

    if (duration <= Duration.zero) {
      apply(targetZoom, targetScroll);
      return true;
    }

    final startZoom = camera.x.zoom;
    final startScroll = camera.position;
    final anim = _GeoCameraAnimNode(
      duration: duration,
      onUpdate: (t) {
        if (coord.isDisposed) return false;
        final curved = Curves.easeInOutCubic.transform(t);
        final z = lerpDouble(startZoom, targetZoom, curved)!;
        final sx = lerpDouble(startScroll.dx, targetScroll.dx, curved)!;
        final sy = lerpDouble(startScroll.dy, targetScroll.dy, curved)!;
        apply(z, Offset(sx, sy));
        return true;
      },
    );
    _activeAnim = anim;
    _scheduler = coord.context.animScheduler;
    _scheduler!.addAnimation(anim);
    return true;
  }

  void _stopAnim() {
    final anim = _activeAnim;
    final scheduler = _scheduler;
    _activeAnim = null;
    _scheduler = null;
    if (anim != null) {
      anim.stop();
      scheduler?.removeAnimation(anim);
    }
  }

  @override
  void dispose() {
    _stopAnim();
  }
}

final class _GeoCameraAnimNode extends BaseAnimNode {
  final Duration duration;
  final bool Function(double t) onUpdate;

  _GeoCameraAnimNode({required this.duration, required this.onUpdate});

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
