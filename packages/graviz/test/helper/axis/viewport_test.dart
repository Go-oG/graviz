import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';

void main() {
  group('FiniteViewport', () {
    test('拒绝零尺寸和非有限滚动值', () {
      final viewport = FiniteViewport(viewSize: 100, maxZoom: 2);

      expect(() => viewport.setViewSize(0), throwsArgumentError);
      expect(() => viewport.scrollTo(double.nan), throwsArgumentError);
      expect(() => viewport.scrollTo(double.infinity), throwsArgumentError);
    });

    test('公开缩放入口保持中心数据位置并发送事件', () {
      final viewport = FiniteViewport(viewSize: 100, maxZoom: 4);
      final events = <ViewportEvent>[];
      final subscription = viewport.listen(events.add);

      viewport.setZoom(2);

      expect(viewport.zoom, 2);
      expect(viewport.scroll, 50);
      expect(events, [ViewportEvent.zoomChange]);
      subscription.dispose();
    });
  });

  group('InfiniteViewport', () {
    test('窗口像素滚动增量会按缩放倍数转换为世界坐标', () {
      final viewport = InfiniteViewport(viewSize: 200, zoom: 2);

      expect(viewport.scrollByView(40), true);

      expect(viewport.scroll, 20);
      expect(viewport.contentToView(20), 0);
      expect(viewport.contentToView(40), 40);
    });

    test('支持任意方向的有限世界坐标滚动', () {
      final viewport = InfiniteViewport(viewSize: 200);

      expect(viewport.contentLength, double.infinity);
      expect(viewport.scrollTo(-1000000), true);
      expect(viewport.scroll, -1000000);
      expect(viewport.scrollTo(1000000), true);
      expect(viewport.scroll, 1000000);
    });

    test('按数据点缩放时将指定世界坐标固定到指定窗口位置', () {
      final viewport = InfiniteViewport(viewSize: 100, maxZoom: 4);

      expect(viewport.zoomAtData(2, 20, 60), true);

      expect(viewport.scroll, -10);
      expect(viewport.contentToView(20), 60);
    });

    test('局部归一化位置与可见世界坐标互为逆变换', () {
      final viewport = InfiniteViewport(viewSize: 200, zoom: 2, scroll: 30);

      final content = viewport.pixelOf(0.25);

      expect(content, 55);
      expect(viewport.normalizeOf(content, includeScroll: false), closeTo(0.25, 1e-9));
      expect(viewport.contentToView(content), 50);
    });
  });

  test('CoordViewport批处理抛出异常后仍发送已发生的状态变化', () {
    final x = InfiniteViewport(viewSize: 100);
    final y = InfiniteViewport(viewSize: 100);
    final viewport = CoordViewport(x: x, y: y);
    final events = <CoordViewportEvent>[];
    final subscription = viewport.listen(events.add);

    expect(
      () => viewport.batch<void>(() {
        x.scrollTo(25);
        throw StateError('failed');
      }),
      throwsStateError,
    );

    expect(x.scroll, 25);
    expect(events, hasLength(1));
    expect(events.single.xEvent, ViewportEvent.scrollChange);
    expect(events.single.yEvent, isNull);
    subscription.dispose();
    viewport.dispose();
    x.dispose();
    y.dispose();
  });

  test('CoordViewport统一有限轴和无限轴的二维坐标转换', () {
    final viewport = CoordViewport(
      x: FiniteViewport(viewSize: 100, maxZoom: 4, zoom: 2, scroll: 20),
      y: InfiniteViewport(viewSize: 200, zoom: 2, scroll: -10),
    );

    const contentPoint = Offset(30, 10);
    final viewPoint = viewport.contentToView(contentPoint);

    expect(viewPoint, const Offset(10, 40));
    expect(viewport.viewToContent(viewPoint), contentPoint);
    expect(viewport.visibleContentRect, const Rect.fromLTRB(20, -10, 120, 90));
    expect(viewport.contentScale, const Offset(1, 2));
    expect(viewport.hasUnboundedContent, true);
    expect(
      viewport.needsLayout(const CoordViewportEvent(xEvent: ViewportEvent.zoomChange)),
      true,
    );
    expect(
      viewport.needsLayout(const CoordViewportEvent(yEvent: ViewportEvent.zoomChange)),
      false,
    );
    viewport.dispose();
  });

  test('WorldCamera原子协调双轴滚动和焦点缩放', () {
    final camera = WorldCamera(
      viewSize: const Size(400, 300),
      position: const Offset(10, -20),
      zoom: 2,
      maxZoom: 8,
    );
    final events = <CoordViewportEvent>[];
    final subscription = camera.listen(events.add);

    expect(camera.scrollByView(const Offset(20, -40)), true);
    expect(camera.position, const Offset(20, -40));
    expect(events, hasLength(1));
    expect(
      () => camera.scrollTo(const Offset(30, double.nan)),
      throwsArgumentError,
    );
    expect(camera.position, const Offset(20, -40));

    const focal = Offset(100, 50);
    final fixedWorld = camera.viewToContent(focal);
    expect(camera.zoomAtView(4, focal), true);

    expect(camera.scale, const Offset(4, 4));
    expect(camera.contentToView(fixedWorld), focal);
    expect(events, hasLength(2));
    expect(events.last.xEvent, ViewportEvent.zoomChange);
    expect(events.last.yEvent, ViewportEvent.zoomChange);
    subscription.dispose();
    camera.dispose();
  });
}
