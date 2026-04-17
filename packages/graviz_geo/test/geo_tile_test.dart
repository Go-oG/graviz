import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:flutter_test/flutter_test.dart';
import 'package:geotypes/geotypes.dart' as gt;
import 'package:graviz/graviz.dart' hide isTrue;
import 'package:graviz_geo/graviz_geo.dart';
import 'package:graviz_geo/src/geo_shape.dart';
import 'package:graviz_geo/src/geo_tile.dart';
import 'package:graviz_geo/src/geo_tile_cache.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final raster in [false, true]) {
    test('负坐标瓦片与双倍像素密度下的跨瓦片描边保持连续 raster=$raster', () async {
      var scale = 1.0, recordings = 0;
      final cache = GeoTileCacher(
        meta: TileMeta(
          contentSize: const Size(32, 32),
          colCount: 1,
          rowCount: 1,
          cellWidth: 32,
          cellHeight: 32,
        ),
        devicePixelRatio: 2,
        cameraScale: () => scale,
        rasterize: raster,
        tilePixels: 16,
        maxCachedTileCount: 4,
        maxTextureBytes: 34 * 34 * 4 * 4,
      );
      addTearDown(cache.dispose);
      final viewport = const Rect.fromLTWH(-16, -16, 32, 32);
      Picture render(Rect area) {
        final recorder = PictureRecorder();
        final canvas = Canvas2.from(() {}, Canvas(recorder)..translate(16, 16));
        cache.paint(canvas, area, (cc, rect) {
          recordings++;
          cc.drawRect(
            const Rect.fromLTRB(-12, -6, 10, 6),
            Paint()..color = const Color(0x80ff0000),
          );
          return PaintResult.painted;
        });
        return recorder.endRecording();
      }

      final picture = render(viewport);
      final image = await picture.toImage(32, 32);
      final bytes = (await image.toByteData())!;
      for (final x in [5, 14, 15, 16, 17, 25]) {
        expect(bytes.getUint8((16 * 32 + x) * 4 + 3), 128, reason: 'x=$x');
      }
      expect(bytes.getUint8((16 * 32 + 28) * 4 + 3), 0);
      image.dispose();
      picture.dispose();
      expect(recordings, 4);
      render(viewport).dispose();
      expect(recordings, 4);
      cache.invalidate([const Rect.fromLTWH(-12, -12, 2, 2)]);
      render(viewport).dispose();
      expect(recordings, 5);
      render(viewport.shift(const Offset(16, 0))).dispose();
      expect(recordings, 7);
      expect(cache.tileCount, 4);
      expect(cache.textureBytes, raster ? 34 * 34 * 4 * 4 : 0);
      scale = 2;
      render(const Rect.fromLTWH(-16, -16, 8, 8)).dispose();
      expect(recordings, 8);
      cache.invalidateAll();
      expect(cache.textureBytes, 0);
      expect(cache.tileCount, 0);
    });
  }

  test('后台解析与投影保留 TopoJSON 坐标和异步异常', () async {
    final features = await GeoFeatureParser.parseStringAsync(
      '{"type":"Topology","arcs":[[[0,1],[32,1]]],"objects":{"roads":{"type":"LineString","arcs":[0]}}}',
      object: 'roads',
    );
    final geometry = features.single.geometry!;
    final result = await compute(
      GeoProjectionJob.run,
      GeoProjectionJob(
        const GeoProjection(type: GeoProjectionType.identity, fit: GeoFit.none),
        const Rect.fromLTWH(0, 0, 32, 16),
        EdgeInsets.zero,
        true,
        features,
        [geometry],
        {},
        features,
        true,
      ),
    );
    final layer = result.$1.single;
    expect(layer.bounds, const Rect.fromLTRB(0, 1, 32, 1));
    expect(result.$2.single, const Offset(16, 1));
    expect(layer.hitsStroke(const Offset(10, 1), 1, 0, false), isTrue);
    await expectLater(
      GeoFeatureParser.parseStringAsync('[]'),
      throwsFormatException,
    );
  });

  test('折线按像素误差选择细节且线段命中使用全精度几何', () {
    final line = gt.LineString(
      coordinates: [
        for (var i = 0; i < 2048; i++) gt.Position(i, i.isEven ? 0 : 0.45),
      ],
    );
    final builder = GeoPathBuilder(
      bounds: Rect.zero,
      features: [],
      projection: const GeoProjection(
        type: GeoProjectionType.identity,
        fit: GeoFit.none,
      ),
    );
    final layer = GeoTileLayer.project(builder, line, simplify: true);
    final exact = layer.path(radius: 0).computeMetrics().single.length;
    final coarse = layer
        .path(radius: 0, tolerance: 1)
        .computeMetrics()
        .single
        .length;
    final fine = layer
        .path(radius: 0, tolerance: 0.01)
        .computeMetrics()
        .single
        .length;
    expect(coarse, lessThan(exact * .95));
    expect(fine, closeTo(exact, 0.01));
    expect(layer.hitsStroke(const Offset(1301, .45), .02, 0, false), isTrue);
  });

  test('视口落在外环内且不含边界时保留孔洞', () {
    List<gt.Position> ring(double radius, bool reverse) {
      final sequence = [
        for (var i = 0; i < 1024; i++)
          gt.Position(
            radius * math.cos(i * math.pi / 512),
            radius * math.sin(i * math.pi / 512),
          ),
      ];
      sequence.add(sequence.first);
      return reverse ? sequence.reversed.toList() : sequence;
    }

    final polygon = gt.Polygon(coordinates: [ring(100, false), ring(5, true)]);
    final builder = GeoPathBuilder(
      bounds: Rect.zero,
      features: [],
      projection: const GeoProjection(
        type: GeoProjectionType.identity,
        fit: GeoFit.none,
      ),
    );
    final layer = GeoTileLayer.project(builder, polygon, simplify: true);
    final tile = layer.path(
      radius: 0,
      region: const Rect.fromLTRB(-10, -10, 10, 10),
    );
    final outline = builder.buildPolygon(polygon);
    for (final p in [Offset.zero, const Offset(8, 0), const Offset(1, 1)]) {
      expect(tile.contains(p), outline.contains(p));
    }
    const offset = Offset(200, 130);
    final shape = GeoPathShape.projected(
      layer,
      offset: offset,
      radius: 0,
      scale: () => 4,
      simplifyPixels: 1,
      hitAsArea: true,
      hitStroke: false,
      strokeWidth: 0,
    );
    addTearDown(shape.dispose);
    for (var x = -105.25; x < 106; x += 1.5) {
      final p = Offset(x, 1);
      expect(shape.contains(offset + p), outline.contains(p), reason: 'x=$x');
    }
  });

  test('面命中索引保留孔洞、重合边、退化环和多岛的非零绕数', () {
    final builder = GeoPathBuilder(
      bounds: Rect.zero,
      features: [],
      projection: const GeoProjection(
        type: GeoProjectionType.identity,
        fit: GeoFit.none,
      ),
    );
    List<gt.Position> square(int x, int y, int size) => [
      gt.Position(x, y),
      gt.Position(x + size, y),
      gt.Position(x + size, y + size),
      gt.Position(x, y + size),
      gt.Position(x, y),
    ];
    final outer = square(0, 0, 10);
    final multi = gt.MultiPolygon(
      coordinates: [
        [outer, square(2, 2, 5).reversed.toList()],
        [square(10, 0, 10)],
        [square(24, 0, 10), square(24, 0, 10).reversed.toList()],
        [square(37, 0, 10), square(37, 0, 10)],
        [
          [gt.Position(0, 20), gt.Position(8, 20), gt.Position(0, 20)],
        ],
        for (var i = 0; i < 12; i++) [square(i * 4, 30, 2)],
      ],
    );
    final layer = GeoTileLayer.project(builder, multi, simplify: true);
    final reference = layer.path(radius: 0);
    for (var y = -1.0; y <= 33; y += 0.5) {
      for (var x = -1.0; x <= 48; x += 0.5) {
        final point = Offset(x, y);
        expect(
          layer.containsArea(point),
          reference.contains(point),
          reason: '$point',
        );
      }
    }
  });

  test('水平射线经过浮点分块接缝时维持相同的内外判断', () {
    final polygon = gt.Polygon(
      coordinates: [
        [
          gt.Position(0, 0),
          gt.Position(100, 0),
          for (var i = 1; i <= 126; i++) gt.Position(100, i * 80.1 / 126),
          gt.Position(100, 100),
          gt.Position(0, 100),
          gt.Position(0, 0),
        ],
      ],
    );
    final layer = GeoTileLayer.project(
      GeoPathBuilder(
        bounds: Rect.zero,
        features: [],
        projection: const GeoProjection(
          type: GeoProjectionType.identity,
          fit: GeoFit.none,
        ),
      ),
      polygon,
      simplify: false,
    );
    expect(layer.containsArea(const Offset(50, 80.0999995)), isTrue);
  });

  test('分散的几何集合只精查指针所在的子图形', () {
    final children = [
      for (var i = 0; i < 256; i++)
        _CountingRegion(Rect.fromLTWH(i * 10.0, 0, 5, 5)),
    ];
    final shape = GeoFeatureShape([
      for (final child in children)
        (
          shape: child,
          style: const PaintStyle.fill(fillColor: Color(0xff000000)),
        ),
    ], useLayerStyle: true);
    addTearDown(shape.dispose);
    expect(shape.contains(const Offset(2542, 2)), isTrue);
    expect(shape.contains(const Offset(2548, 2)), isFalse);
    expect(children.fold<int>(0, (sum, child) => sum + child.queries), 1);
  });

  test('路径增长只绘制已到达的轮廓 组合形状保留线面样式', () async {
    final path = Path()
      ..moveTo(2, 5)
      ..lineTo(12, 5)
      ..moveTo(17, 5)
      ..lineTo(27, 5);
    const style = PaintStyle.stroke(
      strokeColor: Color(0xff000000),
      strokeWidth: 2,
    );
    final layer = GeoPathShape(path, false, hitAsArea: false);
    final shape = GeoFeatureShape([
      (shape: layer, style: style),
    ], useLayerStyle: true)..animationT = .5;
    final recorder = PictureRecorder();
    shape.draw(Canvas2.from(() {}, Canvas(recorder)), null, style);
    final picture = recorder.endRecording();
    final image = await picture.toImage(32, 12);
    final pixels = (await image.toByteData())!;
    expect(pixels.getUint8((5 * 32 + 9) * 4 + 3), greaterThan(0));
    expect(pixels.getUint8((5 * 32 + 19) * 4 + 3), 0);
    expect(shape.supportsMorphFill, isFalse);
    final mixed = GeoFeatureShape([
      (shape: layer, style: style),
      (
        shape: GeoPathShape(
          Path()..addRect(const Rect.fromLTWH(0, 0, 5, 5)),
          true,
        ),
        style: style,
      ),
    ], useLayerStyle: true);
    expect(mixed.supportsPathMorph, isFalse);
    image.dispose();
    picture.dispose();
    mixed.dispose();
  });

  test('分帧瓦片预算在多帧中持续生效并保护父瓦片和当前视口不被同帧驱逐', () {
    var scale = 1.0;
    var recordings = 0;
    final cache = GeoTileCacher(
      meta: TileMeta(
        contentSize: const Size(64, 64),
        colCount: 1,
        rowCount: 1,
        cellWidth: 64,
        cellHeight: 64,
      ),
      devicePixelRatio: 1,
      cameraScale: () => scale,
      rasterize: true,
      tilePixels: 32,
      maxCachedTileCount: 64,
      maxTextureBytes: 34 * 34 * 4 * 64,
      maxTilesPerFrame: 2,
    );
    addTearDown(cache.dispose);

    void paintArea(Rect area) {
      final recorder = PictureRecorder();
      final canvas = Canvas2.from(() {}, Canvas(recorder));
      cache.paint(canvas, area, (cc, rect) {
        recordings++;
        cc.drawRect(rect, Paint()..color = const Color(0xff336699));
        return PaintResult.painted;
      });
      recorder.endRecording().dispose();
    }

    // level 0: 4 个父瓦片
    paintArea(const Rect.fromLTWH(0, 0, 64, 64));
    expect(recordings, 4);

    // 放大到 level 1: 16 个子瓦片，每帧最多建 2 个（不会在第 2 帧一次性全建完）
    scale = 2.0;
    paintArea(const Rect.fromLTWH(0, 0, 64, 64));
    expect(recordings, 6);
    paintArea(const Rect.fromLTWH(0, 0, 64, 64));
    expect(recordings, 8);
    paintArea(const Rect.fromLTWH(0, 0, 64, 64));
    expect(recordings, 10);

    // 显存预算小于单屏全部瓦片时，仍保护当前视口瓦片不发生同帧自驱逐（超预算瓦片降级为矢量 Picture）
    final tight = GeoTileCacher(
      meta: TileMeta(
        contentSize: const Size(64, 64),
        colCount: 1,
        rowCount: 1,
        cellWidth: 64,
        cellHeight: 64,
      ),
      devicePixelRatio: 2,
      cameraScale: () => 1.0,
      rasterize: true,
      tilePixels: 32,
      maxCachedTileCount: 8,
      // 仅够 2 张光栅瓦片，但视口有 4 张瓦片
      maxTextureBytes: 66 * 66 * 4 * 2,
    );
    addTearDown(tight.dispose);
    var tightRecordings = 0;
    void paintTight() {
      final recorder = PictureRecorder();
      final canvas = Canvas2.from(() {}, Canvas(recorder));
      tight.paint(canvas, const Rect.fromLTWH(0, 0, 64, 64), (cc, rect) {
        tightRecordings++;
        cc.drawRect(rect, Paint()..color = const Color(0xff000000));
        return PaintResult.painted;
      });
      recorder.endRecording().dispose();
    }

    paintTight();
    expect(tightRecordings, 4);
    expect(tight.tileCount, 4);
    expect(tight.textureBytes, lessThanOrEqualTo(66 * 66 * 4 * 2));
    // 静止重绘应 100% 命中缓存
    paintTight();
    expect(tightRecordings, 4);
  });

  test('单趟投影质心覆盖带孔面与几何集合且非交互图层可跳过面索引', () {
    final polygon = gt.Polygon(
      coordinates: [
        [
          gt.Position(0, 0),
          gt.Position(20, 0),
          gt.Position(20, 20),
          gt.Position(0, 20),
          gt.Position(0, 0),
        ],
        [
          gt.Position(5, 5),
          gt.Position(5, 15),
          gt.Position(15, 15),
          gt.Position(15, 5),
          gt.Position(5, 5),
        ],
      ],
    );
    final feature = GeoFeature(geometry: polygon);
    final result = GeoProjectionJob.run(
      GeoProjectionJob(
        const GeoProjection(type: GeoProjectionType.identity, fit: GeoFit.none),
        const Rect.fromLTWH(0, 0, 100, 100),
        EdgeInsets.zero,
        false,
        [feature],
        [polygon],
        {},
        [feature],
        false,
        buildHitIndex: false,
      ),
    );
    expect(result.$2.single, const Offset(10, 10));
    // buildHitIndex=false 时跳过 _PolygonIndex 构建
    expect(result.$1.single.containsArea(const Offset(2, 2)), isFalse);
  });

  test('GeoMark.interactive 配置传递与复制保持一致', () {
    final feature = GeoFeature(geometry: gt.Point(coordinates: gt.Position(0, 0)));
    final mark = GeoMark(features: [feature], interactive: false);
    expect(mark.interactive, isFalse);
    final copied = mark.copyWith(
      id: 'm2',
      coordId: 'c1',
      encoders: const [],
      dataProvider: mark.dataProvider,
    );
    expect(copied.interactive, isFalse);
  });
}

class _CountingRegion extends GeoPathShape {
  int queries = 0;

  _CountingRegion(Rect rect)
    : super(Path()..addRect(rect), true, hitStroke: false);

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) {
    queries++;
    return super.contains(point, accuracy: accuracy);
  }
}
