import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart' show Directionality, SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:geotypes/geotypes.dart' as gt;
import 'package:graviz/graviz.dart' hide isTrue;
import 'package:graviz_geo/graviz_geo.dart';
import 'package:graviz_geo/src/geo_roam.dart';
import 'package:graviz_geo/src/geo_shape.dart';
import 'package:graviz_geo/src/geo_tile.dart';
import 'package:graviz_geo/src/geo_view.dart';

void main() {
  test('屏幕空间缩放策略正确换算线宽、点半径与缩放下命中容差', () {
    expect(resolveGeoScaledSize(2.0, 4.0, GeoScaleMode.world), 2.0);
    expect(resolveGeoScaledSize(2.0, 4.0, GeoScaleMode.screen), 0.5);
    expect(resolveGeoScaledSize(2.0, 4.0, GeoScaleMode.dampened), 1.0);

    var zoom = 1.0;
    final line = gt.LineString(coordinates: [gt.Position(0, 0), gt.Position(100, 0)]);
    final builder = GeoPathBuilder(
      bounds: Rect.zero,
      features: const [],
      projection: const GeoProjection(type: GeoProjectionType.identity, fit: GeoFit.none),
    );
    final layer = GeoTileLayer.project(builder, line, simplify: false);
    final shape = GeoPathShape.projected(
      layer,
      offset: Offset.zero,
      radius: 0,
      scale: () => zoom,
      simplifyPixels: 0,
      hitAsArea: false,
      hitStroke: true,
      strokeWidth: 2,
      strokeScaleMode: GeoScaleMode.screen,
      pointScaleMode: GeoScaleMode.screen,
    );
    addTearDown(shape.dispose);

    // 缩小到 0.25x：3 屏幕像素 = 12 世界单位，距线 10 世界单位（2.5 屏幕像素）应可命中
    zoom = 0.25;
    expect(shape.contains(const Offset(50, 10)), isTrue);
    expect(shape.contains(const Offset(50, 14)), isFalse);

    // 放大到 10x：3 屏幕像素 = 0.3 世界单位，距线 1 世界单位（10 屏幕像素）不应误命中
    zoom = 10.0;
    expect(shape.contains(const Offset(50, 0.25)), isTrue);
    expect(shape.contains(const Offset(50, 1.0)), isFalse);
  });

  testWidgets('GeoRoamInteraction 支持二维拖拽、双向滚轮缩放、边界约束与双击缩放', (tester) async {
    final coord = CustomCoord(id: 'geo_roam_coord');
    final feature = GeoFeature(
      id: 'box',
      properties: const {'name': 'Box'},
      geometry: gt.Polygon(
        coordinates: [
          [
            gt.Position(0, 0),
            gt.Position(10, 0),
            gt.Position(10, 10),
            gt.Position(0, 10),
            gt.Position(0, 0),
          ],
        ],
      ),
    );
    final mark = GeoMark(
      coordId: coord.id,
      features: [feature],
      projection: const GeoProjection(type: GeoProjectionType.equirectangular),
      label: DataLabel(
        text: (_) => LabelData([const LabelItem('Box')]),
        position: (_) => LabelPosition.center,
      ),
    );
    final controller = ChartController();
    addTearDown(controller.dispose);
    final option = ChartOption(
      coord: [coord],
      marks: [mark],
      interactions: [
        GeoRoamInteraction(
          minZoom: 0.5,
          maxZoom: 16.0,
          doubleTapAnimationDuration: Duration.zero,
          enableFling: false,
        ),
        ElementHighlight(),
      ],
    );

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox(
          width: 400,
          height: 300,
          child: Chart(option, controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final coordView = controller.context!.viewManager.coordViews.single;
    final camera = coordView.worldCamera!;
    expect(camera.scale.dx, closeTo(1.0, 1e-6));

    // 1. 滚轮向上放大
    final center = tester.getCenter(find.byType(Chart));
    tester.binding.handlePointerEvent(
      PointerScrollEvent(position: center, scrollDelta: const Offset(0, -200)),
    );
    await tester.pump();
    final zoomedIn = camera.scale.dx;
    expect(zoomedIn, greaterThan(1.1));
    expect(camera.scale.dy, closeTo(zoomedIn, 1e-6));

    // 2. 滚轮向下缩小（验证双向缩放修复）
    tester.binding.handlePointerEvent(
      PointerScrollEvent(position: center, scrollDelta: const Offset(0, 400)),
    );
    await tester.pump();
    expect(camera.scale.dx, lessThan(zoomedIn));
    expect(camera.scale.dx, lessThan(1.0));

    // 3. 二维拖拽平移（X 与 Y 均响应）并受边界约束不拖飞
    final beforePan = camera.position;
    await tester.drag(find.byType(Chart), const Offset(50, 40));
    await tester.pump();
    expect(camera.position.dx, isNot(closeTo(beforePan.dx, 1e-3)));
    expect(camera.position.dy, isNot(closeTo(beforePan.dy, 1e-3)));

    // 极端拖拽会被 constrainBounds 钳制在有限范围内
    await tester.drag(find.byType(Chart), const Offset(50000, 50000));
    await tester.pump();
    expect(camera.position.dx.abs(), lessThan(2000));
    expect(camera.position.dy.abs(), lessThan(2000));

    // 4. 双击放大
    final beforeDoubleTap = camera.scale.dx;
    await tester.tapAt(center);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(center);
    await tester.pumpAndSettle();
    expect(camera.scale.dx, greaterThan(beforeDoubleTap * 1.5));
  });

  testWidgets('悬停高亮要素走动态叠加层且不击穿底层静态瓦片缓存', (tester) async {
    final coord = CustomCoord(id: 'geo_overlay_coord');
    final f1 = GeoFeature(
      id: 'left',
      geometry: gt.Polygon(
        coordinates: [
          [
            gt.Position(0, 0),
            gt.Position(10, 0),
            gt.Position(10, 10),
            gt.Position(0, 10),
            gt.Position(0, 0),
          ],
        ],
      ),
    );
    final f2 = GeoFeature(
      id: 'right',
      geometry: gt.Polygon(
        coordinates: [
          [
            gt.Position(10, 0),
            gt.Position(20, 0),
            gt.Position(20, 10),
            gt.Position(10, 10),
            gt.Position(10, 0),
          ],
        ],
      ),
    );
    final mark = GeoMark(
      coordId: coord.id,
      features: [f1, f2],
      tileCache: true,
      useImageTileCache: false,
      projection: const GeoProjection(type: GeoProjectionType.equirectangular),
    );
    final bgMark = GeoMark(
      coordId: coord.id,
      features: [GeoSphere()],
      interactive: false,
      projection: const GeoProjection(type: GeoProjectionType.equirectangular),
    );
    final controller = ChartController();
    addTearDown(controller.dispose);
    final option = ChartOption(
      coord: [coord],
      marks: [bgMark, mark],
      interactions: [ElementHighlight(debounceWait: Duration.zero)],
    );

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox(
          width: 400,
          height: 200,
          child: Chart(option, controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final views = controller.context!.viewManager.markViewMap.values.whereType<GeoView>().toList();
    final bgView = views.firstWhere((v) => !v.mark.interactive);
    final regionView = views.firstWhere((v) => v.mark.interactive);
    expect(bgView.isInteractive, isFalse);
    expect(regionView.isInteractive, isTrue);

    // 悬停到左侧区域中心，确认命中 regionView 且 bgView 保持无状态
    final regionElements = regionView.getAllElements().whereType<MarkElement>().toList();
    final targetGlobal = regionView.localToGlobal(regionElements.first.boundary.boxCenter, includeScroll: true);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: const Offset(10, 10));
    await tester.pumpAndSettle();
    await mouse.moveTo(targetGlobal);
    await tester.pumpAndSettle();

    final bgElements = bgView.getAllElements().whereType<MarkElement>();
    expect(bgElements.every((e) => e.status.isEmpty), isTrue);
    expect(regionElements.any((e) => e.containsState(NodeState.active)), isTrue);
  });

  testWidgets('GeoGlobeRotateInteraction 可动态更新球面旋转角', (tester) async {
    final coord = CustomCoord(id: 'geo_globe_coord');
    final mark = GeoMark(
      coordId: coord.id,
      features: [GeoSphere()],
      projection: GeoProjection(type: GeoProjectionType.orthographic, rotate: const [0, 0, 0]),
    );
    final controller = ChartController();
    addTearDown(controller.dispose);
    List<double>? rotated;
    final option = ChartOption(
      coord: [coord],
      marks: [mark],
      interactions: [
        GeoGlobeRotateInteraction(onRotate: (r) => rotated = r),
      ],
    );

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox(
          width: 300,
          height: 300,
          child: Chart(option, controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.byType(Chart), const Offset(60, -30));
    await tester.pumpAndSettle();

    expect(rotated, isNotNull);
    expect(rotated![0], isNot(0.0));
    expect(rotated![1], isNot(0.0));
  });
}
