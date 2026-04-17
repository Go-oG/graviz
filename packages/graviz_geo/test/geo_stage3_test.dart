import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:flutter/widgets.dart' show Center, Directionality, SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:geotypes/geotypes.dart' as gt;
import 'package:graviz/graviz.dart' hide isTrue;
import 'package:graviz_geo/graviz_geo.dart';
import 'package:graviz_geo/src/geo_shape.dart';
import 'package:graviz_geo/src/geo_tile.dart';
import 'package:graviz_geo/src/geo_view.dart';

void main() {
  test('Polylabel 视觉中心落在凹多边形内部而几何质心落在外部', () {
    // 凹 U 形多边形：几何质心位于中间凹槽外部，视觉中心应稳稳落在 U 形陆地内
    final uShape = gt.Polygon(
      coordinates: [
        [
          gt.Position(0, 0),
          gt.Position(100, 0),
          gt.Position(100, 100),
          gt.Position(80, 100),
          gt.Position(80, 20),
          gt.Position(20, 20),
          gt.Position(20, 100),
          gt.Position(0, 100),
          gt.Position(0, 0),
        ],
      ],
    );
    final feature = GeoFeature(geometry: uShape);
    final centroidRes = GeoProjectionJob.run(
      GeoProjectionJob(
        const GeoProjection(type: GeoProjectionType.identity, fit: GeoFit.none),
        const Rect.fromLTWH(0, 0, 100, 100),
        EdgeInsets.zero,
        false,
        [feature],
        [uShape],
        {},
        [feature],
        false,
        labelAnchor: GeoLabelAnchor.centroid,
      ),
    );
    final visualRes = GeoProjectionJob.run(
      GeoProjectionJob(
        const GeoProjection(type: GeoProjectionType.identity, fit: GeoFit.none),
        const Rect.fromLTWH(0, 0, 100, 100),
        EdgeInsets.zero,
        false,
        [feature],
        [uShape],
        {},
        [feature],
        false,
        labelAnchor: GeoLabelAnchor.visualCenter,
      ),
    );

    final layer = visualRes.$1.single;
    final centroid = centroidRes.$2.single!;
    final visualCenter = visualRes.$2.single!;
    expect(layer.containsArea(centroid), isFalse);
    expect(layer.containsArea(visualCenter), isTrue);
  });

  test('多边形支持 LOD 抽稀且多环空间索引正确裁剪局部瓦片', () {
    final ring = <gt.Position>[
      for (var i = 0; i < 512; i++)
        gt.Position(
          100 * math.cos(i * 2 * math.pi / 512),
          100 * math.sin(i * 2 * math.pi / 512),
        ),
    ];
    ring.add(ring.first);
    final circle = gt.Polygon(coordinates: [ring]);
    final builder = GeoPathBuilder(
      bounds: Rect.zero,
      features: const [],
      projection: const GeoProjection(type: GeoProjectionType.identity, fit: GeoFit.none),
    );
    final layer = GeoTileLayer.project(builder, circle, simplify: true);
    final fullLen = layer.path(radius: 0, tolerance: 0).computeMetrics().single.length;
    final coarseLen = layer.path(radius: 0, tolerance: 4.0).computeMetrics().single.length;
    expect(coarseLen, lessThan(fullLen));
    expect(layer.containsArea(Offset.zero), isTrue);

    // 32 个分散岛屿触发 _RingIndex（>16 环）
    final islands = gt.MultiPolygon(
      coordinates: [
        for (var i = 0; i < 32; i++)
          [
            [
              gt.Position(i * 20, 0),
              gt.Position(i * 20 + 10, 0),
              gt.Position(i * 20 + 10, 10),
              gt.Position(i * 20, 10),
              gt.Position(i * 20, 0),
            ],
          ],
      ],
    );
    final multiLayer = GeoTileLayer.project(builder, islands, simplify: true);
    final tilePath = multiLayer.path(radius: 0, region: const Rect.fromLTWH(195, -5, 20, 20));
    expect(tilePath.contains(const Offset(205, 5)), isTrue);
    expect(tilePath.contains(const Offset(5, 5)), isFalse);
  });

  test('GeoFeatureShape 单层支持内联透明度且同几何更新跳过 PathMorph', () {
    final square = gt.Polygon(
      coordinates: [
        [
          gt.Position(0, 0),
          gt.Position(10, 0),
          gt.Position(10, 10),
          gt.Position(0, 10),
          gt.Position(0, 0),
        ],
      ],
    );
    final builder = GeoPathBuilder(
      bounds: Rect.zero,
      features: const [],
      projection: const GeoProjection(type: GeoProjectionType.identity, fit: GeoFit.none),
    );
    final layer = GeoTileLayer.project(builder, square, simplify: false);
    final a = GeoFeatureShape([
      (
        shape: GeoPathShape.projected(
          layer,
          offset: Offset.zero,
          radius: 0,
          scale: () => 1.0,
          simplifyPixels: 0,
          hitAsArea: true,
          hitStroke: false,
          strokeWidth: 0,
        ),
        style: const PaintStyle.fill(fillColor: Color(0xff112233)),
      ),
    ], useLayerStyle: true);
    final b = GeoFeatureShape([
      (
        shape: GeoPathShape.projected(
          layer,
          offset: Offset.zero,
          radius: 0,
          scale: () => 1.0,
          simplifyPixels: 0,
          hitAsArea: true,
          hitStroke: false,
          strokeWidth: 0,
        ),
        style: const PaintStyle.fill(fillColor: Color(0xff445566)),
      ),
    ], useLayerStyle: true);
    addTearDown(a.dispose);
    addTearDown(b.dispose);

    expect(a.supportsInlineAlpha, isTrue);
    expect(a.hasSameMorphGeometry(b), isTrue);
    final lerp = a.prepareLerp(b);
    expect(identical(lerp(0.5), a.getPath()), isTrue);
  });

  testWidgets('GeoController 支持坐标双向换算、多图层共享拟合、flyTo、fitFeature 与复位', (tester) async {
    final coord = CustomCoord(id: 'geo_ctrl_coord');
    final regionA = GeoFeature(
      id: 'a',
      geometry: gt.Polygon(
        coordinates: [
          [
            gt.Position(100, 20),
            gt.Position(110, 20),
            gt.Position(110, 30),
            gt.Position(100, 30),
            gt.Position(100, 20),
          ],
        ],
      ),
    );
    final regionB = GeoFeature(
      id: 'b',
      geometry: gt.Polygon(
        coordinates: [
          [
            gt.Position(110, 20),
            gt.Position(120, 20),
            gt.Position(120, 30),
            gt.Position(110, 30),
            gt.Position(110, 20),
          ],
        ],
      ),
    );
    final city = GeoFeature(
      id: 'city',
      geometry: gt.Point(coordinates: gt.Position(105, 25)),
    );

    final chartController = ChartController();
    final geoController = GeoController(chartController, coordId: coord.id);
    addTearDown(geoController.dispose);
    addTearDown(chartController.dispose);

    final option = ChartOption(
      coord: [coord],
      marks: [
        GeoMark(
          coordId: coord.id,
          features: [regionA, regionB],
          projection: const GeoProjection(type: GeoProjectionType.mercator),
          style: (_, _) => const PaintStyle(
            fillColor: Color(0xFF93BED4),
            strokeColor: Color(0xFFFFFFFF),
            strokeWidth: 1,
          ),
        ),
        GeoMark(
          coordId: coord.id,
          features: [city],
          projection: const GeoProjection(type: GeoProjectionType.mercator),
          // 默认点样式带描边，同时验证描边点合批
          zIndex: 10,
        ),
      ],
    );

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 400,
            height: 300,
            child: Chart(option, controller: chartController),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 多个同坐标系图层共享完全一致的拟合投影参数
    final views = chartController.context!.viewManager.markViewMap.values.whereType<GeoView>().toList();
    expect(views, hasLength(2));
    expect(views[0].resolvedProjection?.scale, closeTo(views[1].resolvedProjection!.scale!, 1e-6));
    expect(views[0].resolvedProjection?.translate, views[1].resolvedProjection?.translate);

    // 经纬度 <-> 屏幕坐标可逆换算
    final cityPos = gt.Position(105, 25);
    final screen = geoController.projectToScreen(cityPos)!;
    final roundTrip = geoController.screenToGeo(screen)!;
    expect(roundTrip.lng, closeTo(105, 1e-5));
    expect(roundTrip.lat, closeTo(25, 1e-5));

    // 可视地理包围盒有效
    final geoBounds = geoController.visibleGeoBounds!;
    expect(geoBounds.minLng, lessThanOrEqualTo(105));
    expect(geoBounds.maxLng, greaterThanOrEqualTo(115));

    // flyTo 将目标居中并缩放到指定倍数
    expect(geoController.flyTo(cityPos, zoom: 4.0, duration: Duration.zero), isTrue);
    await tester.pump();
    expect(geoController.zoom, closeTo(4.0, 1e-6));
    final centeredScreen = geoController.projectToScreen(cityPos)!;
    expect(centeredScreen.dx, closeTo(200, 1.0));
    expect(centeredScreen.dy, closeTo(150, 1.0));

    // fitFeature 自动聚焦要素
    expect(geoController.fitFeature(regionA, duration: Duration.zero), isTrue);
    await tester.pump();
    expect(geoController.zoom, greaterThan(1.0));

    // resetCamera 复位到初始视角
    expect(geoController.resetCamera(duration: Duration.zero), isTrue);
    await tester.pump();
    expect(geoController.zoom, closeTo(1.0, 1e-6));
    expect(geoController.cameraPosition, Offset.zero);
  });
}
