import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:flutter_test/flutter_test.dart';
import 'package:geotypes/geotypes.dart' as gt;
import 'package:graviz_geo/graviz_geo.dart';
import 'package:graviz_geo/src/geo_shape.dart';

void main() {
  test('墨卡托坐标与球面投影的参考值一致并可逆', () {
    final builder = GeoPathBuilder(
      bounds: const Rect.fromLTWH(0, 0, 400, 200),
      features: const [],
      projection: const GeoProjection(
        type: GeoProjectionType.mercator,
        fit: GeoFit.none,
        scale: 100,
        translate: Offset(200, 100),
      ),
    );
    final position = builder.project(gt.Position(45, 45));
    expect(position.dx, closeTo(278.53981633974485, 1e-9));
    expect(position.dy, closeTo(11.8626412980457, 1e-9));
    final original = builder.unproject(position)!;
    expect(original.lng, closeTo(45, 1e-9));
    expect(original.lat, closeTo(45, 1e-9));
  });

  test('单点与单轴数据居中适配且保留非零画布原点和内边距', () {
    final point = _feature(gt.Point(coordinates: gt.Position(120, 30)));
    final builder = GeoPathBuilder(
      bounds: const Rect.fromLTWH(20, 30, 300, 200),
      padding: const EdgeInsets.fromLTRB(10, 20, 30, 40),
      features: [point],
    );
    expect(
      (builder.project((point.geometry as gt.Point).coordinates) -
              const Offset(160, 120))
          .distance,
      lessThan(1e-8),
    );
    for (final coordinates in [
      [
        [0, 0],
        [10, 0],
      ],
      [
        [0, 0],
        [0, 10],
      ],
    ]) {
      final line = gt.LineString(
        coordinates: coordinates.map((p) => gt.Position(p[0], p[1])).toList(),
      );
      final builder = GeoPathBuilder(
        bounds: const Rect.fromLTWH(0, 0, 200, 100),
        features: [_feature(line)],
        projection: const GeoProjection(
          type: GeoProjectionType.equirectangular,
        ),
      );
      final bounds = builder.buildLine(line).getBounds();
      expect(bounds.isFinite, isTrue);
      expect((bounds.center - const Offset(100, 50)).distance, lessThan(1e-8));
    }
  });

  test('共享轮廓使不同数据图层的坐标完全一致', () {
    final region = _feature(
      gt.LineString(coordinates: [gt.Position(0, 0), gt.Position(20, 10)]),
    );
    final point = _feature(gt.Point(coordinates: gt.Position(10, 5)));
    final map = GeoPathBuilder(
      bounds: const Rect.fromLTWH(0, 0, 400, 200),
      features: [region],
    );
    final overlay = GeoPathBuilder(
      bounds: const Rect.fromLTWH(0, 0, 400, 200),
      features: [point],
      fitFeatures: [region],
    );
    expect(
      overlay.project(gt.Position(10, 5)),
      map.project(gt.Position(10, 5)),
    );
  });

  test('两种外环绕序和孔洞绕序都能绘制普通区域且不修改源数据', () {
    final outer = [
      [0, 0],
      [10, 0],
      [10, 10],
      [0, 10],
      [0, 0],
    ];
    final hole = [
      [3, 3],
      [7, 3],
      [7, 7],
      [3, 7],
      [3, 3],
    ];
    for (final reverse in [false, true]) {
      final polygon = gt.Polygon(
        coordinates: [
          (reverse ? outer.reversed : outer)
              .map((p) => gt.Position(p[0], p[1]))
              .toList(),
          hole.map((p) => gt.Position(p[0], p[1])).toList(),
        ],
      );
      final before = polygon.toJson();
      final builder = GeoPathBuilder(
        bounds: const Rect.fromLTWH(0, 0, 200, 100),
        features: [_feature(polygon)],
        projection: const GeoProjection(
          type: GeoProjectionType.equirectangular,
        ),
      );
      final path = builder.buildPolygon(polygon);
      expect(path.contains(builder.project(gt.Position(1, 1))), isTrue);
      expect(path.contains(builder.project(gt.Position(5, 5))), isFalse);
      expect(polygon.toJson(), before);
    }
  });

  test('跨日期变更线的线段被切开且不会横穿世界地图', () {
    final line = gt.LineString(
      coordinates: [gt.Position(170, 10), gt.Position(-170, 10)],
    );
    final builder = GeoPathBuilder(
      bounds: const Rect.fromLTWH(-400, -200, 800, 400),
      features: [_feature(line)],
      projection: const GeoProjection(
        type: GeoProjectionType.equirectangular,
        fit: GeoFit.none,
        scale: 100,
        translate: Offset.zero,
      ),
    );
    final path = builder.buildLine(line);
    final metrics = path.computeMetrics().toList();
    expect(metrics, hasLength(2));
    expect(metrics.every((metric) => metric.length < 25), isTrue);
    final shape = GeoPathShape(path, false, hitAsArea: false);
    expect(shape.contains(Offset(0, -10 * math.pi / 180 * 100)), isFalse);
  });

  test('跨日期变更线的面不填充地图中间且重叠多面不产生孔洞', () {
    final dateline = GeoFeatureParser.parseMap({
      'type': 'Polygon',
      'coordinates': [
        [
          [170, -10],
          [-170, -10],
          [-170, 10],
          [170, 10],
          [170, -10],
        ],
      ],
    }).single;
    final builder = GeoPathBuilder(
      bounds: const Rect.fromLTWH(0, 0, 400, 200),
      features: [dateline],
      projection: const GeoProjection(
        type: GeoProjectionType.equirectangular,
        fit: GeoFit.none,
        scale: 100,
        translate: Offset.zero,
      ),
    );
    final path = builder.buildFeature(dateline);
    expect(path.contains(builder.project(gt.Position(0, 0))), isFalse);
    expect(path.contains(builder.project(gt.Position(175, 0))), isTrue);
    final overlap = GeoFeatureParser.parseMap({
      'type': 'MultiPolygon',
      'coordinates': [
        [
          [
            [0, 0],
            [10, 0],
            [10, 10],
            [0, 10],
            [0, 0],
          ],
        ],
        [
          [
            [5, 0],
            [15, 0],
            [15, 10],
            [5, 10],
            [5, 0],
          ],
        ],
      ],
    }).single;
    expect(
      builder
          .buildFeature(overlap)
          .contains(builder.project(gt.Position(7, 5))),
      isTrue,
    );
  });

  test('极地区域保留环绕球面的外环和孔洞语义', () {
    final feature = GeoFeatureParser.parseMap({
      'type': 'Polygon',
      'coordinates': [
        [
          for (final longitude in [-180, 135, 90, 45, 0, -45, -90, -135, -180])
            [longitude, -89.999],
        ],
        [
          [-180, -70],
          [-135, -65],
          [-90, -70],
          [-45, -65],
          [0, -70],
          [45, -65],
          [90, -70],
          [135, -65],
          [180, -70],
          [-180, -70],
        ],
      ],
    }).single;
    final builder = GeoPathBuilder(
      bounds: const Rect.fromLTWH(0, 0, 400, 200),
      features: [feature],
      fitFeatures: [GeoSphere()],
    );
    final path = builder.buildFeature(feature);
    expect(path.contains(builder.project(gt.Position(0, 0))), isFalse);
    expect(path.contains(builder.project(gt.Position(0, -80))), isTrue);
  });

  test('仅适配宽度模式保持地图比例并允许高度溢出', () {
    final feature = _feature(
      gt.LineString(coordinates: [gt.Position(0, 0), gt.Position(10, 30)]),
    );
    final builder = GeoPathBuilder(
      bounds: const Rect.fromLTWH(0, 0, 200, 100),
      features: [feature],
      projection: const GeoProjection(
        type: GeoProjectionType.equirectangular,
        precision: 0,
        fit: GeoFit.width,
      ),
    );
    final bounds = builder.buildFeature(feature).getBounds();
    expect(bounds.width, closeTo(200, 1e-5));
    expect(bounds.height, closeTo(600, 1e-5));
    expect((bounds.center - const Offset(100, 50)).distance, lessThan(1e-5));
  });

  test('球面大圆连线会在墨卡托投影下自适应采样', () {
    final line = gt.LineString(
      coordinates: [gt.Position(-60, 40), gt.Position(60, 40)],
    );
    final builder = GeoPathBuilder(
      bounds: const Rect.fromLTWH(0, 0, 400, 200),
      features: [_feature(line)],
      projection: const GeoProjection(
        type: GeoProjectionType.mercator,
        fit: GeoFit.none,
        scale: 100,
        translate: Offset.zero,
        precision: 0.1,
      ),
    );
    expect(
      builder.buildLine(line).getBounds().top,
      lessThan(builder.project(line.coordinates.first).dy - 30),
    );
  });

  test('正射二维投影裁掉背面点并生成地球轮廓', () {
    final builder = GeoPathBuilder(
      bounds: const Rect.fromLTWH(0, 0, 200, 200),
      features: [GeoSphere()],
      projection: const GeoProjection(type: GeoProjectionType.orthographic),
    );
    expect(builder.projectVisible(gt.Position(180, 0)), isNull);
    expect(builder.projectVisible(gt.Position(0, 0)), isNotNull);
    final sphere = builder.buildSphere().getBounds();
    expect(sphere.left, closeTo(0, 0.01));
    expect(sphere.top, closeTo(0, 0.01));
    expect(sphere.width, closeTo(200, 0.01));
    expect(sphere.height, closeTo(200, 0.01));
    final hidden = gt.Point(coordinates: gt.Position(180, 0));
    expect(builder.buildGeometry(hidden).computeMetrics(), isEmpty);
  });

  test('平面投影的点和路径共用裁剪范围', () {
    final builder = GeoPathBuilder(
      bounds: const Rect.fromLTWH(0, 0, 200, 200),
      features: const [],
      projection: const GeoProjection(
        type: GeoProjectionType.identity,
        fit: GeoFit.none,
        clipExtent: Rect.fromLTRB(50, 50, 100, 100),
      ),
    );
    expect(builder.projectVisible(gt.Position(25, 75)), isNull);
    expect(builder.projectVisible(gt.Position(75, 75)), const Offset(75, 75));
    final line = gt.LineString(
      coordinates: [gt.Position(0, 75), gt.Position(150, 75)],
    );
    expect(
      builder.buildLine(line).getBounds(),
      const Rect.fromLTRB(50, 75, 100, 75),
    );
  });

  test('内置投影都能绘制适用区域并返回有限坐标', () {
    for (final type in GeoProjectionType.values) {
      final point = type == GeoProjectionType.albersUsa
          ? gt.Position(-100, 40)
          : gt.Position(10, 20);
      final feature = _feature(gt.Point(coordinates: point));
      final builder = GeoPathBuilder(
        bounds: const Rect.fromLTWH(0, 0, 200, 100),
        features: [feature],
        projection: GeoProjection(type: type),
      );
      expect(builder.projectVisible(point), isNotNull, reason: type.name);
      expect(
        builder.buildFeature(feature).getBounds().isFinite,
        isTrue,
        reason: type.name,
      );
      expect(
        (builder.project(point) - const Offset(100, 50)).distance,
        lessThan(1e-6),
        reason: type.name,
      );
    }
  });

  test('空数据和空几何集合不产生无效路径', () {
    final empty = _feature(gt.GeometryCollection(geometries: []));
    final builder = GeoPathBuilder(
      bounds: const Rect.fromLTWH(0, 0, 100, 100),
      features: [empty],
    );
    expect(builder.buildFeature(empty).computeMetrics(), isEmpty);
    expect(builder.centroid(empty), isNull);
    expect(builder.project(gt.Position(0, 0)).dx.isFinite, isTrue);
  });

  test('球面轮廓可在集合中解析并保留标识和属性', () {
    final features = GeoFeatureParser.parseMap({
      'type': 'FeatureCollection',
      'features': [
        {
          'type': 'Feature',
          'id': 'world',
          'properties': {'name': 'World'},
          'geometry': {'type': 'Sphere'},
        },
        {'type': 'Feature', 'geometry': null},
      ],
    });
    expect(features, hasLength(1));
    expect(features.single, isA<GeoSphere>());
    expect(features.single.id, 'world');
    expect(GeoFeatureParser.parseObject(features.single), hasLength(1));
    expect(GeoMark.graticule().single.geometry, isA<gt.MultiLineString>());
  });

  test('线命中依据实际线段而不是包围盒并支持宽描边', () {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(100, 100);
    final line = GeoPathShape(path, false, hitAsArea: false, strokeWidth: 12);
    expect(line.contains(const Offset(10, 90)), isFalse);
    expect(line.contains(const Offset(50, 54)), isTrue);
    final horizontal = GeoPathShape(
      Path()
        ..moveTo(0, 0)
        ..lineTo(100, 0),
      false,
      hitAsArea: false,
    );
    expect(horizontal.contains(const Offset(50, 1)), isTrue);
    expect(horizontal.boundary.asRect.height, greaterThan(0));
  });
}

GeoFeature _feature(gt.GeometryObject geometry) =>
    GeoFeature(geometry: geometry);
