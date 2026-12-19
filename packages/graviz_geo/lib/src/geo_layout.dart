import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart' show compute;

import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:geotypes/geotypes.dart' as gt;
import 'package:graviz/graviz.dart';

import 'geo_coord.dart';
import 'geo_mark.dart';
import 'geo_parser.dart';
import 'geo_projection.dart';
import 'geo_shape.dart';
import 'geo_tile.dart';
import 'geo_view.dart';

/// 在地图投影后生成每个 Feature 的布局属性
class GeoLayout
    extends
        MarkLayout<
          List<GeoFeature>,
          GeoFeature,
          Object?,
          MarkLayoutRuntime<GeoFeature>
        > {
  static final _sharedFitCache = Expando<Map<String, _SharedFitEntry>>(
    'geoSharedFitCache',
  );

  const GeoLayout();

  /// 数据变更时清除同坐标系的共享拟合缓存，确保后续布局重新拟合范围
  static void invalidateCoordFitCache(Context context, String coordKey) {
    _sharedFitCache[context]?.remove(coordKey);
  }

  @override
  bool get isDynamicLayout => false;

  @override
  MarkLayoutRuntime<GeoFeature> invert(
    Context context,
    Mark mark,
    List<GeoFeature> data,
    List<LeafElement> nodeList,
    MarkLayoutRuntime<GeoFeature>? oldDR,
  ) => MarkLayoutRuntime(
    mark: mark,
    context: context,
    data: data,
    sourceElementList: nodeList,
    vertexElementList: List.of(nodeList),
  );

  @override
  void doLayout(
    CoreMarkView view,
    MarkLayoutRuntime<GeoFeature> dr,
    LayoutCallback refresher,
  ) async {
    try {
      await _layout(view as GeoView, dr, refresher);
      if (!refresher.active) return;
      await refresher.rebuildShapes();
      if (refresher.active) refresher.layoutEnd();
    } catch (error, stack) {
      if (refresher.active) refresher.layoutError(error, stack);
    }
  }

  Future<void> _layout(
    GeoView view,
    MarkLayoutRuntime<GeoFeature> dr,
    LayoutCallback refresher,
  ) async {
    final mark = view.mark;
    final context = dr.context;
    final coordKey = context.coordKeyOfMark(mark);
    final peers = context.marks
        .whereType<GeoMark>()
        .where((m) => context.coordKeyOfMark(m) == coordKey)
        .toList();
    // 隐式适配的叠加层共享首个隐式图层的投影和画布内边距
    final reference = mark.fitFeatures == null
        ? peers.firstWhere((m) => m.fitFeatures == null)
        : mark;
    final refView = context.viewManager.markViewMap[reference];
    final activeProjection = refView is GeoView
        ? refView.effectiveProjection
        : reference.projection;
    final bounds = view.selfBox;
    if (reference.padding.horizontal >= bounds.width ||
        reference.padding.vertical >= bounds.height) {
      for (final node in dr.sourceElementList) {
        node.attr = NoneLayoutAttr.none;
      }
      view.setContentBounds(null);
      view.setResolvedProjection(null, bounds);
      return;
    }

    final needsAutoFit =
        activeProjection.fit != GeoFit.none &&
        !(activeProjection.scale != null && activeProjection.translate != null);
    final canShareFit =
        needsAutoFit &&
        mark.fitFeatures == null &&
        activeProjection.factory == null;

    GeoProjection effectiveProj = activeProjection;
    Completer<(double, Offset)>? ownFitCompleter;
    Map<String, _SharedFitEntry>? coordFitMap;
    String? sharedFitKey;

    if (canShareFit) {
      coordFitMap = _sharedFitCache[context] ??= <String, _SharedFitEntry>{};
      sharedFitKey = _buildFitKey(
        coordKey,
        bounds,
        activeProjection,
        reference.padding,
        reference.normalizeWinding,
        peers,
      );
      final existing = coordFitMap[coordKey];
      if (existing != null && existing.key == sharedFitKey) {
        final (cachedScale, cachedTranslate) = await existing.future;
        if (!refresher.active) return;
        effectiveProj = activeProjection.copyWith(
          fit: GeoFit.none,
          scale: cachedScale,
          translate: cachedTranslate,
        );
      } else {
        ownFitCompleter = Completer<(double, Offset)>();
        coordFitMap[coordKey] = _SharedFitEntry(
          sharedFitKey,
          ownFitCompleter.future,
        );
      }
    }

    final willFitNow =
        effectiveProj.fit != GeoFit.none &&
        !(effectiveProj.scale != null && effectiveProj.translate != null);

    // 仅在需要拟合时收集 outline 与 margins，复用缓存的叠加层彻底跳过底图遍历与样式回调
    final List<GeoFeature> outline;
    final Set<gt.GeometryObject?> fitGeometries;
    final Map<gt.GeometryObject?, double> margins;
    final styles = Map<GeoFeature, List<_LayerSpec>>.identity();

    if (willFitNow) {
      outline =
          mark.fitFeatures ??
          [for (final peer in peers) ...peer.dataProvider.value];
      fitGeometries = Set<gt.GeometryObject?>.identity();
      for (final f in outline) {
        fitGeometries.addAll(_parts(f));
      }
      margins = Map<gt.GeometryObject?, double>.identity();
      final scanPeers = mark.fitFeatures == null ? peers : <GeoMark>[mark];
      for (final peer in scanPeers) {
        final rows = context.dataManager.markNodes(peer);
        final rowMap = Map<Object?, LeafElement>.identity();
        for (final row in rows) {
          rowMap[row.datum.origin] = row;
        }
        for (final (index, feature) in peer.dataProvider.value.indexed) {
          final row = rowMap[feature];
          final specs = _specs(
            peer,
            feature,
            row?.datum.rowData.index ?? index,
            row,
          );
          if (identical(peer, mark)) styles[feature] = specs;
          for (final spec in specs) {
            if (!fitGeometries.contains(spec.geometry)) continue;
            final extent =
                spec.radius +
                (spec.style.canDrawStroke ? spec.style.strokeWidth / 2 : 0);
            if (extent > (margins[spec.geometry] ?? 0)) {
              margins[spec.geometry] = extent;
            }
          }
        }
      }
    } else {
      outline = const <GeoFeature>[];
      fitGeometries = const {};
      margins = const {};
    }

    final rowSpecs = <List<_LayerSpec>>[];
    final uniqueGeometries = <gt.GeometryObject?>[];
    final uniqueSet = Set<gt.GeometryObject?>.identity();
    for (final row in dr.sourceElementList) {
      final f = row.datum.origin as GeoFeature;
      final specs = styles[f] ?? _specs(mark, f, row.datum.rowData.index, row);
      rowSpecs.add(specs);
      for (final spec in specs) {
        if (uniqueSet.add(spec.geometry)) {
          uniqueGeometries.add(spec.geometry);
        }
      }
    }

    // 若已确定 (scale, translate)（例如筛选、专题图属性更新或共享拟合命中），优先从视图层缓存复用已投影几何
    final Map<gt.GeometryObject?, GeoTileLayer>? reusableCache;
    final List<gt.GeometryObject?> toProject;
    if (!willFitNow && effectiveProj.factory == null) {
      final cacheKey = _buildLayerCacheKey(
        effectiveProj,
        bounds,
        reference.padding,
        reference.normalizeWinding,
        mark.simplifyTolerance > 0,
        mark.interactive,
        mark.label != null,
        mark.labelAnchor,
      );
      reusableCache = view.layerCacheFor(cacheKey);
      toProject = [
        for (final g in uniqueGeometries)
          if (!reusableCache.containsKey(g)) g,
      ];
    } else {
      reusableCache = null;
      toProject = uniqueGeometries;
    }

    final projectedMap = Map<gt.GeometryObject?, GeoTileLayer>.identity();
    if (reusableCache != null) {
      for (final g in uniqueGeometries) {
        final cached = reusableCache[g];
        if (cached != null) projectedMap[g] = cached;
      }
    }

    double fittedScale;
    Offset fittedTranslate;

    if (toProject.isEmpty && !willFitNow) {
      fittedScale = effectiveProj.scale ?? 150.0;
      fittedTranslate = effectiveProj.translate ?? Offset.zero;
    } else {
      final labelsForJob = <GeoFeature>[];
      if (mark.label != null && toProject.isNotEmpty) {
        // 仅传入未命中缓存的几何占位以激活单趟质心/视觉中心计算
        for (final g in toProject) {
          labelsForJob.add(g == null ? GeoSphere() : GeoFeature(geometry: g));
        }
      }
      final job = GeoProjectionJob(
        effectiveProj,
        bounds,
        reference.padding,
        reference.normalizeWinding,
        outline.map(_onlyGeometry).toList(growable: false),
        toProject,
        margins,
        labelsForJob,
        mark.simplifyTolerance > 0,
        buildHitIndex: mark.interactive,
        labelAnchor: mark.labelAnchor,
      );
      final useWorker =
          effectiveProj.factory == null &&
          (_largeEnough(toProject, mark.workerVertexThreshold) ||
              _largeEnough(fitGeometries, mark.workerVertexThreshold));

      final (List<GeoTileLayer>, List<Offset?>, double, Offset) result;
      try {
        result = useWorker
            ? await compute(
                GeoProjectionJob.runWithTransform,
                job,
                debugLabel: 'Geo projection',
              )
            : GeoProjectionJob.runWithTransform(job);
      } catch (error, stack) {
        if (ownFitCompleter != null && !ownFitCompleter.isCompleted) {
          if (coordFitMap?[coordKey]?.key == sharedFitKey) {
            coordFitMap?.remove(coordKey);
          }
          ownFitCompleter.completeError(error, stack);
        }
        rethrow;
      }

      fittedScale = result.$3;
      fittedTranslate = result.$4;
      if (ownFitCompleter != null && !ownFitCompleter.isCompleted) {
        ownFitCompleter.complete((fittedScale, fittedTranslate));
      }
      if (!refresher.active) return;

      for (var i = 0; i < toProject.length; i++) {
        projectedMap[toProject[i]] = result.$1[i];
      }
      if (effectiveProj.factory == null) {
        final resolved = effectiveProj.copyWith(
          fit: GeoFit.none,
          scale: fittedScale,
          translate: fittedTranslate,
        );
        final cacheKey = _buildLayerCacheKey(
          resolved,
          bounds,
          reference.padding,
          reference.normalizeWinding,
          mark.simplifyTolerance > 0,
          mark.interactive,
          mark.label != null,
          mark.labelAnchor,
        );
        final targetCache = view.layerCacheFor(cacheKey);
        for (var i = 0; i < toProject.length; i++) {
          targetCache[toProject[i]] = result.$1[i];
        }
      }
    }

    final resolvedProjection = effectiveProj.copyWith(
      fit: GeoFit.none,
      scale: fittedScale,
      translate: fittedTranslate,
    );
    view.setResolvedProjection(resolvedProjection, bounds);

    Rect? layerContentBounds;
    final needLabels = mark.label != null;
    for (final (index, row) in dr.sourceElementList.indexed) {
      final parts = <_GeoLayer>[];
      GeoCentroidStats? mergedStats;
      Offset? bestVisualCenter;
      var bestVisualArea = 0.0;
      for (final spec in rowSpecs[index]) {
        final geometry = projectedMap[spec.geometry]!;
        final partBounds = geometry.bounds;
        if (partBounds != null) {
          parts.add((
            geometry: geometry,
            style: spec.style,
            radius: spec.radius,
          ));
          layerContentBounds =
              layerContentBounds?.expandToInclude(partBounds) ?? partBounds;
        }
        if (needLabels) {
          final stats = geometry.centroidStats;
          if (stats != null) {
            mergedStats = mergedStats == null
                ? stats
                : mergedStats.merge(stats);
          }
          if (mark.labelAnchor == GeoLabelAnchor.visualCenter) {
            final vc = geometry.visualCenter ?? geometry.resolveVisualCenter();
            if (vc != null) {
              final area = stats?.area2.abs() ?? 0.0;
              if (bestVisualCenter == null || area >= bestVisualArea) {
                bestVisualArea = area;
                bestVisualCenter = vc;
              }
            }
          }
        }
      }
      final Offset? anchor;
      if (!needLabels) {
        anchor = null;
      } else if (mark.labelAnchor == GeoLabelAnchor.visualCenter &&
          bestVisualCenter != null) {
        anchor = bestVisualCenter;
      } else {
        anchor = mergedStats?.centroid;
      }
      row.attr = _GeoLayoutAttr(parts, anchor);
    }
    view.setContentBounds(layerContentBounds);
  }

  static String _projectionSignature(GeoProjection p) =>
      '${p.type.index}|${p.center}|${p.rotate}|${p.parallels}|${p.angle}|${p.reflectX}|${p.reflectY}|'
      '${p.precision}|${p.clipAngle}|${p.clipExtent}|${p.fit.index}|${p.scale}|${p.translate}|'
      '${identityHashCode(p.factory)}';

  static String _buildFitKey(
    String coordKey,
    Rect bounds,
    GeoProjection projection,
    EdgeInsets padding,
    bool rewind,
    List<GeoMark> peers,
  ) {
    final peerHash = Object.hashAll([
      for (final p in peers) ...[
        identityHashCode(p),
        identityHashCode(p.dataProvider.value),
        p.dataProvider.value.length,
        if (p.dataProvider.value.isNotEmpty)
          identityHashCode(p.dataProvider.value.first),
        if (p.dataProvider.value.length > 1)
          identityHashCode(p.dataProvider.value.last),
      ],
    ]);
    return '$coordKey|$bounds|$padding|$rewind|${_projectionSignature(projection)}|$peerHash';
  }

  static String _buildLayerCacheKey(
    GeoProjection projection,
    Rect bounds,
    EdgeInsets padding,
    bool rewind,
    bool simplify,
    bool interactive,
    bool hasLabel,
    GeoLabelAnchor anchor,
  ) =>
      '$bounds|$padding|$rewind|$simplify|$interactive|$hasLabel|${anchor.index}|${_projectionSignature(projection)}';

  static GeoFeature _onlyGeometry(GeoFeature feature) => feature is GeoSphere
      ? GeoSphere()
      : GeoFeature(geometry: feature.geometry);

  static Iterable<gt.GeometryObject?> _parts(GeoFeature f) sync* {
    if (f is GeoSphere) {
      yield null;
      return;
    }
    yield* _flatten(f.geometry);
  }

  static Iterable<gt.GeometryObject> _flatten(
    gt.GeometryObject? geometry,
  ) sync* {
    if (geometry is gt.GeometryCollection) {
      for (final child in geometry.geometries) {
        yield* _flatten(child);
      }
    } else if (geometry != null) {
      yield geometry;
    }
  }

  static List<_LayerSpec> _specs(
    GeoMark mark,
    GeoFeature f,
    int index,
    LeafElement? row,
  ) {
    final result = <_LayerSpec>[];
    final encoded = row?.datum.style;
    double? radius;
    for (final geometry in _parts(f)) {
      final point = geometry is gt.Point || geometry is gt.MultiPoint;
      final line = geometry is gt.LineString || geometry is gt.MultiLineString;
      final PaintStyle style;
      if (point) {
        style = encoded ?? mark.layerStyle.point(f, index);
        radius ??= row?.datum.width == null
            ? mark.pointRadiusMapper?.call(f, index) ?? mark.pointRadius
            : row!.datum.width! / 2;
        if (!radius.isFinite || radius <= 0) continue;
      } else if (line) {
        style = GeoPathShape.lineStyle(
          encoded ?? mark.layerStyle.line(f, index),
        );
      } else {
        style = encoded ?? mark.layerStyle.polygon(f, index);
      }
      if (style.canDraw) {
        result.add((
          geometry: geometry,
          style: style,
          radius: point ? radius! : 0,
        ));
      }
    }
    return result;
  }

  static bool _largeEnough(
    Iterable<gt.GeometryObject?> geometries,
    int threshold,
  ) {
    var count = 0;
    for (final geometry in geometries) {
      count += switch (geometry) {
        gt.MultiPoint g => g.coordinates.length,
        gt.LineString g => g.coordinates.length,
        gt.MultiLineString g => g.coordinates.fold<int>(
          0,
          (n, p) => n + p.length,
        ),
        gt.Polygon g => g.coordinates.fold<int>(0, (n, p) => n + p.length),
        gt.MultiPolygon g =>
          g.coordinates.expand((p) => p).fold<int>(0, (n, p) => n + p.length),
        _ => 1,
      };
      if (count >= threshold) return true;
    }
    return false;
  }
}

final class _SharedFitEntry {
  final String key;
  final Future<(double, Offset)> future;

  const _SharedFitEntry(this.key, this.future);
}

final class _GeoLayoutAttr extends LayoutAttr {
  final List<_GeoLayer> layers;
  final Offset? centroid;

  _GeoLayoutAttr(this.layers, this.centroid);

  @override
  Boundary? createBoundary(MarkView view) {
    if (layers.isEmpty) return null;
    return offsetBoundary(
      RectBoundary.fromRect(
        layers
            .map(
              (l) => l.geometry.bounds!.inflate(
                l.radius +
                    (l.style.canDrawStroke ? l.style.strokeWidth / 2 : 0),
              ),
            )
            .reduce((a, b) => a.expandToInclude(b)),
      ),
    );
  }

  @override
  Shape toShape(
    MarkView view,
    MarkElement element,
    ShapeSpec shapeType,
    LineStyle lineStyle,
    List<double> dash,
  ) {
    if (layers.isEmpty) return EmptyShape();
    final offset = layoutOffset ?? Offset.zero;
    final geoView = view as GeoView;
    return GeoFeatureShape(
      [
        for (final l in layers)
          (
            shape: GeoPathShape.projected(
              l.geometry,
              offset: offset,
              radius: l.radius,
              simplifyPixels: geoView.mark.simplifyTolerance,
              scale: () => geoView.cameraScale,
              hitAsArea:
                  l.geometry.kind != GeoPartKind.line && l.style.canDrawArea,
              hitStroke: l.style.canDrawStroke,
              strokeWidth: l.style.strokeWidth,
              strokeScaleMode: geoView.mark.strokeScaleMode,
              pointScaleMode: geoView.mark.pointScaleMode,
              dash: dash,
            ),
            style: l.style,
          ),
      ],
      useLayerStyle: element is LeafElement && element.datum.style == null,
      centroid: centroid == null ? null : centroid! + offset,
      dash: dash,
    );
  }
}

typedef _GeoLayer = ({GeoTileLayer geometry, PaintStyle style, double radius});

typedef _LayerSpec = ({
  gt.GeometryObject? geometry,
  PaintStyle style,
  double radius,
});
