import 'dart:async';
import 'dart:ui';

import 'package:flutter/rendering.dart' show ContainerLayer, PaintingContext;
import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide isTrue;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('零透明度在普通和合成绘制中均跳过 Mark', () {
    for (final composited in [false, true]) {
      final view = _View(_Context())..opacity = 0;
      if (composited) {
        final layer = ContainerLayer();
        final context = PaintingContext(layer, const Rect.fromLTWH(0, 0, 200, 200));
        view.draw(Canvas2(() {}, context));
        layer.removeAllChildren();
      } else {
        _record((canvas) => view.draw(canvas));
      }
      expect(view.paintCalls, 0);
      view.dispose();
    }
  });

  test('简单元素渐入无需逐元素创建透明图层', () {
    final setup = _SceneSetup();
    final targets = List.generate(1000, (i) => _Element(setup.context, '$i'));
    final scene = setup.scene(const [], targets);
    final counter = _record((canvas) => scene.draw(canvas, setup.root, 0.5));
    expect(counter.saveLayerCount, 0);
    expect(counter.drawRRectCount, 1000);
    for (final element in targets) {
      expect(element.shape.alpha, 1);
      element.dispose();
    }
  });

  test('普通 Canvas 在应用节点位置后进行局部裁剪', () {
    final view = _ClipNode(_Context());
    _record(view.draw);
    expect(view.localClip, const Rect.fromLTWH(0, 0, 10, 10));
    view.dispose();
  });

  test('过渡绘制按元素 drawOrder 排列', () {
    final setup = _SceneSetup();
    final upper = _Element(setup.context, 'upper')..drawOrder = 10;
    final lower = _Element(setup.context, 'lower')
      ..drawOrder = 0
      ..style = const PaintStyle.fill(fillColor: Color(0xFF0000FF));
    final recorder = PictureRecorder();
    final canvas = _ColorCanvas(Canvas(recorder));
    setup.scene(const [], [upper, lower]).draw(canvas, setup.root, 0.5);
    expect(canvas.colors, [0x0000FF, 0xFF0000]);
    recorder.endRecording().dispose();
    upper.dispose();
    lower.dispose();
  });

  test('拆分和合并的标签每个逻辑元素只绘制一次', () {
    final setup = _SceneSetup();
    final source = _Element(setup.context, 'source')..labels.add(Text2(text: '来源标签', alignPoint: const Offset(20, 20)));
    final targets = List.generate(100, (i) => _Element(setup.context, '$i'));
    final split = setup.scene([source], targets, targetGroup: 'source');
    final splitCounter = _record((canvas) => split.draw(canvas, setup.root, 0.5));
    expect(splitCounter.drawParagraphCount, 1);
    expect(splitCounter.saveLayerCount, 1);
    final merge = setup.scene(targets, [source], sourceGroup: 'source');
    final mergeCounter = _record((canvas) => merge.draw(canvas, setup.root, 0.5));
    expect(mergeCounter.drawParagraphCount, 1);
    expect(mergeCounter.saveLayerCount, 1);
    source.dispose();
    for (final element in targets) {
      element.dispose();
    }
  });

  test('文字与路径之间保留原始文字并使用渐隐降级', () {
    final setup = _SceneSetup();
    final source = _Element(setup.context, 'same')..shape = TextShape(text: '文字', alignPoint: const Offset(20, 20));
    final target = _Element(setup.context, 'same');
    final scene = setup.scene([source], [target]);
    final counter = _record((canvas) => scene.draw(canvas, setup.root, 0.5));
    expect(counter.drawParagraphCount, 1);
    expect(counter.drawRRectCount, 1);
    expect(counter.drawPathCount, 0);
    source.dispose();
    target.dispose();
  });

  test('形变保留坐标内容缩放和平移并剔除裁剪外的路径', () {
    final context = _Context();
    final coord = _Coord(context);
    final view = _View(context);
    coord.addViewInner(view, relayout: false);
    final frame = KeyframeFrame(key: 'frame', root: coord);
    final source = _Element(context, 'same');
    final target = _Element(context, 'same')..shape = RectShape(left: 20, top: 20, right: 40, bottom: 40);
    final scene = KeyframeTransitionScene(
      const KeyframeMatcher<KeyframeVisualElement>().match(
        [_item(frame, view, source)],
        [_item(frame, view, target)],
      ),
    );
    final recorder = PictureRecorder();
    final canvas = _PathCanvas(Canvas(recorder));
    scene.draw(canvas, coord, 0.5);
    expect(canvas.bounds.single, const Rect.fromLTRB(35, 37, 65, 67));
    recorder.endRecording().dispose();
    source.shape = RectShape(left: 500, top: 500, right: 520, bottom: 520);
    target.shape = RectShape(left: 600, top: 600, right: 620, bottom: 620);
    final counter = _record((canvas) => scene.draw(canvas, coord, 0.5));
    expect(counter.drawPathCount, 0);
    source.dispose();
    target.dispose();
  });

  test('形变保留阴影且不修改目标 Shape 的动画状态', () {
    final setup = _SceneSetup();
    final source = _Element(setup.context, 'same');
    final target = _Element(setup.context, 'same');
    target.style = const PaintStyle.fill(fillColor: Color(0xFF000000), shadow: [fw.BoxShadow(blurRadius: 2)]);
    final scene = setup.scene([source], [target]);
    final counter = _record((canvas) => scene.draw(canvas, setup.root, 0.5));
    expect(counter.drawPathCount + counter.drawRRectCount, greaterThan(1));
    expect(target.shape.morphState, isNull);
    source.dispose();
    target.dispose();
  });

  test('复杂路径只准备一次并在几何版本变化后重新准备', () {
    final source = _PreparedPath(Path()..addRect(const Rect.fromLTWH(0, 0, 10, 10)));
    final target = _PreparedPath(Path()..addRect(const Rect.fromLTWH(20, 0, 10, 10)));
    final node = MorphNode(begin: source, end: target);
    for (var i = 0; i < 60; i++) {
      node.lerp(i / 60);
    }
    expect(source.preparations, 1);
    source.update(Path()..addRect(const Rect.fromLTWH(40, 0, 10, 10)));
    expect(node.lerp(0)!.getBounds().left, closeTo(40, 0.01));
    expect(source.preparations, 2);
    source.dispose();
    target.dispose();
  });

  test('未就绪时等待通知且合法空帧可以播放', () async {
    final context = _Context();
    final source = _View(context);
    final target = _View(context)..ready = false;
    final view = _timing(context, [source, target]);
    view.transitionTo(1);
    expect(view.currentMatchResult, isNull);
    expect(context.scheduler.nodes, isEmpty);
    target.ready = true;
    target.changed();
    await Future<void>.delayed(Duration.zero);
    expect(view.currentMatchResult!.isEmpty, isTrue);
    expect(context.scheduler.nodes, hasLength(1));
    view.dispose();
  });

  test('停止等待后不会被迟到的布局完成通知重新启动', () async {
    final context = _Context();
    final source = _View(context);
    final target = _View(context)..ready = false;
    final view = _timing(context, [source, target]);
    view.transitionTo(1);
    view.stop();
    target.ready = true;
    target.changed();
    await Future<void>.delayed(Duration.zero);
    expect(context.scheduler.nodes, isEmpty);
    expect(view.isTransitioning, false);
    view.dispose();
  });

  test('元素集合变化后丢弃旧过渡并重新匹配', () async {
    final context = _Context();
    final source = _View(context)..elements.add(_Element(context, 'a'));
    final target = _View(context)..elements.add(_Element(context, 'a'));
    final view = _timing(context, [source, target]);
    view.transitionTo(1);
    final first = view.currentMatchResult;
    target.elements.add(_Element(context, 'b'));
    target.changed();
    await Future<void>.delayed(Duration.zero);
    expect(view.currentMatchResult, isNot(same(first)));
    expect(view.currentMatchResult!.transitions, hasLength(2));
    expect(context.scheduler.nodes, hasLength(1));
    view.dispose();
  });

  test('非 Mark 内容只记录一次且隐藏 Mark 不执行绘制', () {
    final context = _Context();
    final source = _View(context)..elements.add(_Element(context, 'a'));
    final target = _View(context)..elements.add(_Element(context, 'a'));
    final from = _Group(context)..addViewInner(source, relayout: false);
    final to = _Group(context)..addViewInner(target, relayout: false);
    final view = _timing(context, [from, to]);
    view.transitionTo(1);
    context.scheduler.nodes.single.advanceFrame(0);
    context.scheduler.nodes.single.advanceFrame(500000);
    for (var i = 0; i < 2; i++) {
      final counter = _record(view.dispatchDraw);
      expect(counter.drawPictureCount, 2);
      expect(counter.drawPathCount + counter.drawRRectCount, 1);
    }
    expect(source.paintCalls + target.paintCalls, 0);
    expect(from.paintCalls + to.paintCalls, 2);
    expect(source.opacity, 1);
    expect(target.opacity, 1);
    view.dispose();
  });

  test('带组透明度的关键帧使用完整子树渐隐以保持合成语义', () {
    final context = _Context();
    final source = _View(context)..elements.add(_Element(context, 'a'));
    final target = _View(context)..elements.add(_Element(context, 'a'));
    final from = _Group(context)
      ..opacity = 0.5
      ..addViewInner(source, relayout: false);
    final to = _Group(context)..addViewInner(target, relayout: false);
    final view = _timing(context, [from, to]);
    view.transitionTo(1);
    context.scheduler.nodes.single.advanceFrame(0);
    context.scheduler.nodes.single.advanceFrame(500000);
    final counter = _record(view.dispatchDraw);
    expect(counter.drawPictureCount, 2);
    expect(counter.drawPathCount, 0);
    expect(source.paintCalls, 1);
    expect(target.paintCalls, 1);
    view.dispose();
  });

  test('稳定图层键允许跨帧重排同名元素所属的图层', () {
    final context = _Context();
    _View layer(String key) => _View(context, layerKey: key)..elements.add(_Element(context, 'same'));
    final a = layer('a');
    final b = layer('b');
    final nextA = layer('a');
    final nextB = layer('b');
    final from = _Group(context)..addViews([a, b]);
    final to = _Group(context)..addViews([nextB, nextA]);
    final view = _timing(context, [from, to], layerKeyOf: (frame, view, index) => (view as _View).layerKey);
    view.transitionTo(1);
    final updates = view.currentMatchResult!.ofType(KeyframeTransitionType.update);
    expect(updates, hasLength(2));
    for (final update in updates) {
      expect((update.from.single.value.view as _View).layerKey, (update.to.single.value.view as _View).layerKey);
    }
    view.dispose();
  });

  test('只布局活动帧与目标帧并屏蔽隐藏帧和过渡中的交互', () {
    final context = _Context();
    final children = List.generate(3, (_) => _View(context));
    final view = _timing(context, children);
    void layout(LayoutReason reason) {
      view.measure(reason, const MeasureSpec.exactly(200), const MeasureSpec.exactly(200));
      view.layout(reason, 0, 0, 200, 200);
    }

    layout(LayoutReason.firstLayout);
    expect(children.map((child) => child.layoutCalls), [1, 0, 0]);
    expect(children.map((child) => child.isInteractive), [true, false, false]);
    view.transitionTo(1);
    layout(LayoutReason.childMounted);
    expect(children[1].layoutCalls, 1);
    expect(children[2].layoutCalls, 0);
    expect(children.every((child) => !child.isInteractive), isTrue);
    view.showFrame(1);
    expect(children.map((child) => child.isInteractive), [false, true, false]);
    view.dispose();
  });

  test('连续播放仅注册一个节点且切段保留超出的时间', () {
    final context = _Context();
    final view = _timing(context, List.generate(4, (_) => _View(context)), curve: fw.Curves.linear);
    view.play();
    final node = context.scheduler.nodes.single;
    context.scheduler.advanceTo(0);
    context.scheduler.advanceTo(1250000);
    expect(view.activeFrameIndex, 1);
    expect(view.transitionProgress, closeTo(0.25, 1e-9));
    expect(context.scheduler.nodes.single, same(node));
    context.scheduler.advanceTo(2500000);
    expect(view.activeFrameIndex, 2);
    expect(view.transitionProgress, closeTo(0.5, 1e-9));
    context.scheduler.advanceTo(3000000);
    expect(view.activeFrameIndex, 3);
    expect(view.isPlaying, false);
    expect(view.isTransitioning, false);
    expect(context.scheduler.nodes, isEmpty);
    expect(context.scheduler.addedCount, 1);
    view.dispose();
  });

  test('掉帧后在同一 tick 推进多个已就绪段', () {
    final context = _Context();
    final changed = <int>[];
    final view = _timing(
      context,
      List.generate(5, (_) => _View(context)),
      curve: fw.Curves.linear,
      onFrameChanged: changed.add,
    );
    view.play();
    context.scheduler.advanceTo(0);
    context.scheduler.advanceTo(2500000);
    expect(view.activeFrameIndex, 2);
    expect(view.transitionProgress, closeTo(0.5, 1e-9));
    expect(changed, [1, 2]);
    context.scheduler.advanceTo(4000000);
    expect(changed, [1, 2, 3, 4]);
    expect(view.isPlaying, false);
    expect(context.scheduler.addedCount, 1);
    view.dispose();
  });

  test('每段独立采样曲线并复用全局时钟', () {
    final context = _Context();
    final view = _timing(context, List.generate(3, (_) => _View(context)), curve: fw.Curves.easeIn);
    view.play();
    context.scheduler.advanceTo(0);
    context.scheduler.advanceTo(250000);
    expect(view.transitionProgress, closeTo(fw.Curves.easeIn.transform(0.25), 1e-9));
    context.scheduler.advanceTo(1250000);
    expect(view.activeFrameIndex, 1);
    expect(view.transitionProgress, closeTo(fw.Curves.easeIn.transform(0.25), 1e-9));
    expect(context.scheduler.addedCount, 1);
    view.dispose();
  });

  for (final direction in KeyframeDirection.values) {
    test('单一时间轴保持 ${direction.name} 的循环播放顺序', () {
      final context = _Context();
      final view = _timing(
        context,
        List.generate(3, (_) => _View(context)),
        direction: direction,
        iterationCount: 2,
        duration: const Duration(milliseconds: 10),
      );
      final expected = switch (direction) {
        KeyframeDirection.normal => [1, 2, 0, 1, 2],
        KeyframeDirection.reverse => [1, 0, 2, 1, 0],
        KeyframeDirection.alternate => [1, 2, 1, 0],
        KeyframeDirection.reverseAlternate => [1, 0, 1, 2],
      };
      view.play();
      context.scheduler.advanceTo(0);
      for (var index = 0; index < expected.length; index++) {
        context.scheduler.advanceTo((index + 1) * 10000);
        expect(view.activeFrameIndex, expected[index]);
      }
      expect(context.scheduler.addedCount, 1);
      expect(context.scheduler.nodes, isEmpty);
      expect(view.isPlaying, false);
      view.dispose();
    });
  }

  test('无限循环持续复用同一个节点并可以停止', () {
    final context = _Context();
    final view = _timing(
      context,
      [_View(context), _View(context)],
      iterationCount: null,
      duration: const Duration(milliseconds: 10),
    );
    view.play();
    final node = context.scheduler.nodes.single;
    context.scheduler.advanceTo(0);
    for (var index = 1; index <= 100; index++) {
      context.scheduler.advanceTo(index * 10000);
      expect(view.activeFrameIndex, index % 2);
      expect(context.scheduler.nodes.single, same(node));
    }
    expect(context.scheduler.addedCount, 1);
    view.stop();
    expect(context.scheduler.nodes, isEmpty);
    expect(node.isCanceled, isTrue);
    view.dispose();
  });

  test('中间段等待布局时暂停逻辑时钟且不更换节点', () async {
    final context = _Context();
    final target = _View(context)..ready = false;
    final view = _timing(context, [_View(context), _View(context), target], curve: fw.Curves.linear);
    view.play();
    final node = context.scheduler.nodes.single;
    context.scheduler.advanceTo(0);
    context.scheduler.advanceTo(1250000);
    expect(view.activeFrameIndex, 1);
    expect(view.currentMatchResult, isNull);
    context.scheduler.advanceTo(10000000);
    target.ready = true;
    target.changed();
    await Future<void>.delayed(Duration.zero);
    expect(context.scheduler.nodes.single, same(node));
    context.scheduler.advanceTo(20000000);
    expect(view.transitionProgress, 0);
    context.scheduler.advanceTo(20500000);
    expect(view.transitionProgress, closeTo(0.5, 1e-9));
    context.scheduler.advanceTo(21000000);
    expect(view.activeFrameIndex, 2);
    expect(view.isPlaying, false);
    expect(context.scheduler.addedCount, 1);
    view.dispose();
  });

  test('快照失效后沿用原节点并保留当前段进度', () async {
    final context = _Context();
    final target = _View(context);
    final view = _timing(context, [_View(context), target], curve: fw.Curves.linear);
    view.play();
    final node = context.scheduler.nodes.single;
    context.scheduler.advanceTo(0);
    context.scheduler.advanceTo(400000);
    final result = view.currentMatchResult;
    target.changed();
    context.scheduler.advanceTo(10000000);
    await Future<void>.delayed(Duration.zero);
    expect(view.currentMatchResult, isNot(same(result)));
    expect(view.transitionProgress, closeTo(0.4, 1e-9));
    expect(context.scheduler.nodes.single, same(node));
    context.scheduler.advanceTo(20000000);
    context.scheduler.advanceTo(20300000);
    expect(view.transitionProgress, closeTo(0.7, 1e-9));
    context.scheduler.advanceTo(20600000);
    expect(view.activeFrameIndex, 1);
    expect(context.scheduler.addedCount, 1);
    view.dispose();
  });

  test('重新布局不重建动画节点且保留全局时间', () async {
    final context = _Context();
    final view = _timing(context, [_View(context), _View(context)], curve: fw.Curves.linear);
    void layout(LayoutReason reason, double size) {
      view.measure(reason, MeasureSpec.exactly(size), MeasureSpec.exactly(size));
      view.layout(reason, 0, 0, size, size);
    }

    layout(LayoutReason.firstLayout, 200);
    view.play();
    layout(LayoutReason.childMounted, 200);
    await Future<void>.delayed(Duration.zero);
    final node = context.scheduler.nodes.single;
    context.scheduler.advanceTo(0);
    context.scheduler.advanceTo(400000);
    layout(LayoutReason.canvasSizeChange, 300);
    await Future<void>.delayed(Duration.zero);
    expect(view.transitionProgress, closeTo(0.4, 1e-9));
    expect(context.scheduler.nodes.single, same(node));
    expect(context.scheduler.addedCount, 1);
    view.dispose();
  });

  test('零时长无限循环每次 tick 有界推进', () {
    final context = _Context();
    final view = _timing(context, [_View(context), _View(context)], iterationCount: null, duration: Duration.zero);
    view.play();
    for (var index = 0; index < 10; index++) {
      context.scheduler.advanceTo(index * 16666);
      expect(view.activeFrameIndex, (index + 1) % 2);
      expect(view.isPlaying, isTrue);
    }
    expect(context.scheduler.addedCount, 1);
    view.dispose();
  });

  test('零次播放不注册节点且手动跳转只播放指定过渡', () {
    final context = _Context();
    final view = _timing(context, List.generate(3, (_) => _View(context)), iterationCount: 0, curve: fw.Curves.linear);
    view.play();
    expect(view.isPlaying, false);
    expect(context.scheduler.addedCount, 0);
    view.showFrame(2);
    view.transitionTo(0);
    context.scheduler.advanceTo(0);
    context.scheduler.advanceTo(500000);
    expect(view.activeFrameIndex, 2);
    expect(view.transitionProgress, closeTo(0.5, 1e-9));
    context.scheduler.advanceTo(1000000);
    expect(view.activeFrameIndex, 0);
    expect(view.isTransitioning, false);
    expect(context.scheduler.addedCount, 1);
    view.dispose();
  });

  test('边界回调停止播放后不再准备下一段', () {
    final context = _Context();
    late TimingKeyframeView view;
    view = _timing(
      context,
      List.generate(3, (_) => _View(context)),
      onFrameChanged: (index) {
        if (index == 1) view.stop();
      },
    );
    view.play();
    context.scheduler.advanceTo(0);
    context.scheduler.advanceTo(2000000);
    expect(view.activeFrameIndex, 1);
    expect(view.isPlaying, false);
    expect(view.isTransitioning, false);
    expect(context.scheduler.nodes, isEmpty);
    expect(context.scheduler.addedCount, 1);
    view.dispose();
  });

  test('不变几何使用原生绘制并合并连续的裁剪和矩阵操作', () {
    final setup = _SceneSetup();
    final from = _measuredElements(setup.context, 1000, 10);
    final to = _measuredElements(setup.context, 1000, 10);
    _MeasuredRect.reset();
    final scene = setup.scene(from, to);
    for (final progress in [0.25, 0.5, 0.75]) {
      final counter = _record((canvas) => scene.draw(canvas, setup.root, progress));
      expect(counter.drawRRectCount, 1000);
      expect(counter.drawPathCount, 0);
      expect(counter.saveCount, 1);
      expect(counter.transformCount, 1);
      expect(counter.clipRectCount, 1);
      expect(counter.clipPathCount, 0);
    }
    expect(_MeasuredRect.preparations, 0);
    expect(_MeasuredRect.samples, 0);
    for (final element in from.followedBy(to)) {
      element.dispose();
    }
  });

  test('完全位于运动保守边界外的元素不准备也不采样路径', () {
    final setup = _SceneSetup();
    final from = _measuredElements(setup.context, 1000, 500);
    final to = _measuredElements(setup.context, 1000, 600);
    _MeasuredRect.reset();
    final counter = _record((canvas) => setup.scene(from, to).draw(canvas, setup.root, 0.5));
    expect(counter.drawPathCount, 0);
    expect(_MeasuredRect.preparations, 0);
    expect(_MeasuredRect.samples, 0);
    expect(counter.clipRectCount, 0);
    for (final element in from.followedBy(to)) {
      element.dispose();
    }
  });

  test('运动中途进入视口和没有保守边界的自定义形变不会被提前剔除', () {
    final setup = _SceneSetup();
    final a = _Element(setup.context, 'a')..shape = RectShape(left: -30, top: 10, right: -20, bottom: 20);
    final b = _Element(setup.context, 'a')..shape = RectShape(left: 220, top: 10, right: 230, bottom: 20);
    final crossing = _record((canvas) => setup.scene([a], [b]).draw(canvas, setup.root, 0.5));
    expect(crossing.drawPathCount + crossing.drawRRectCount, 1);
    a.shape = _UnboundedRect(500);
    b.shape = _UnboundedRect(600);
    final custom = _record((canvas) => setup.scene([a], [b]).draw(canvas, setup.root, 0.5));
    expect(custom.drawPathCount, 1);
    a.dispose();
    b.dispose();
  });

  test('提前剔除保留进入视口的阴影和图形平移', () {
    final setup = _SceneSetup();
    final a = _Element(setup.context, 'a')..shape = RectShape(left: -30, top: 10, right: -20, bottom: 20);
    final b = _Element(setup.context, 'a')..shape = RectShape(left: -30, top: 10, right: -20, bottom: 20);
    a.style = b.style = const PaintStyle.fill(
      fillColor: Color(0xFFFF0000),
      shadow: [fw.BoxShadow(offset: Offset(40, 0))],
    );
    final shadow = _record((canvas) => setup.scene([a], [b]).draw(canvas, setup.root, 0.5));
    expect(shadow.drawPathCount, 1);
    a.shape.translateX = b.shape.translateX = 40;
    final transformed = _record((canvas) => setup.scene([a], [b]).draw(canvas, setup.root, 0.5));
    expect(transformed.drawRRectCount, 1);
    a.dispose();
    b.dispose();
  });

  test('整帧渐隐查询匹配结果也不准备形变任务', () {
    final context = _Context();
    final a = _View(context)
      ..opacity = 0.5
      ..elements.addAll(_measuredElements(context, 100, 10));
    final b = _View(context)..elements.addAll(_measuredElements(context, 100, 20));
    _MeasuredRect.reset();
    final view = _timing(context, [a, b]);
    view.transitionTo(1);
    expect(view.currentMatchResult!.transitions, hasLength(100));
    context.scheduler.advanceTo(0);
    context.scheduler.advanceTo(500000);
    final counter = _record(view.dispatchDraw);
    expect(counter.drawPictureCount, 2);
    expect(_MeasuredRect.preparations, 0);
    expect(_MeasuredRect.samples, 0);
    view.dispose();
  });

  test('延迟准备绘制场景仍在过渡启动时校验重复元素键', () {
    final context = _Context();
    final source = _View(context)..elements.addAll([_Element(context, 'same'), _Element(context, 'same')]);
    final target = _View(context);
    final view = _timing(context, [source, target]);
    expect(() => view.transitionTo(1), throwsStateError);
    view.dispose();
  });

  test('不变几何使用绝对透明度而不受目标自身零透明度影响', () {
    final setup = _SceneSetup();
    final a = _Element(setup.context, 'a');
    final b = _Element(setup.context, 'a')..shape.alpha = 0;
    final counter = _record((canvas) => setup.scene([a], [b]).draw(canvas, setup.root, 0.5));
    expect(counter.drawRRectCount, 1);
    expect(b.shape.alpha, 0);
    a.dispose();
    b.dispose();
  });

  test('变换后的可变 Path 裁剪在自身重绘后更新', () {
    final context = _Context();
    final clip = Path()..addRect(const Rect.fromLTWH(0, 0, 30, 30));
    final view = _PathClippedView(context, clip);
    final root = ViewNode(context);
    final frame = KeyframeFrame(key: 'frame', root: root);
    final a = _Element(context, 'a');
    final b = _Element(context, 'a');
    final scene = KeyframeTransitionScene(
      const KeyframeMatcher<KeyframeVisualElement>().match(
        [_item(frame, view, a)],
        [_item(frame, view, b)],
      ),
    );
    expect(_record((canvas) => scene.draw(canvas, root, 0.5)).drawRRectCount, 1);
    clip.reset();
    clip.addRect(const Rect.fromLTWH(100, 100, 30, 30));
    view.repaint();
    expect(_record((canvas) => scene.draw(canvas, root, 0.5)).drawRRectCount, 0);
    a.dispose();
    b.dispose();
    view.dispose();
  });

  test('没有标签时绘制热路径不再逐元素读取标签集合', () {
    final setup = _SceneSetup();
    final a = [for (var i = 0; i < 100; i++) _LabelReadElement(setup.context, '$i')];
    final b = [for (var i = 0; i < 100; i++) _LabelReadElement(setup.context, '$i')];
    final scene = setup.scene(a, b);
    _LabelReadElement.reads = 0;
    for (final progress in [0.25, 0.5, 0.75]) {
      _record((canvas) => scene.draw(canvas, setup.root, progress));
    }
    expect(_LabelReadElement.reads, 0);
    for (final element in a.followedBy(b)) {
      element.dispose();
    }
  });

  test('掉帧只为实际绘制的段准备插值器', () {
    final context = _Context();
    final a = _View(context)..elements.addAll(_measuredElements(context, 100, 10));
    final b = _View(context)..elements.addAll(_measuredElements(context, 100, 20));
    _MeasuredRect.reset();
    final view = _timing(context, [a, b], iterationCount: null, duration: const Duration(milliseconds: 10));
    view.play();
    context.scheduler.advanceTo(0);
    context.scheduler.advanceTo(5000);
    _record(view.dispatchDraw);
    expect(_MeasuredRect.preparations, 100);
    context.scheduler.advanceTo(105000);
    expect(_MeasuredRect.preparations, 100);
    _record(view.dispatchDraw);
    expect(_MeasuredRect.preparations, 100);
    expect(context.scheduler.addedCount, 1);
    view.dispose();
  });

  test('两帧往返四段只布局各帧一次', () async {
    final context = _Context();
    final children = [_View(context), _View(context)];
    final view = _timing(
      context,
      children,
      direction: KeyframeDirection.alternate,
      iterationCount: 4,
      duration: const Duration(milliseconds: 10),
    );
    _layoutTiming(view, LayoutReason.firstLayout);
    view.play();
    _layoutTiming(view, LayoutReason.childMounted);
    await Future<void>.delayed(Duration.zero);
    context.scheduler.advanceTo(0);
    for (var i = 1; i <= 4; i++) {
      context.scheduler.advanceTo(i * 10000);
      expect(view.currentMatchResult != null || !view.isPlaying, isTrue);
    }
    expect(children.map((view) => view.layoutCalls), [1, 1]);
    expect(view.isPlaying, false);
    view.dispose();
  });

  test('新目标帧布局不使未变化源帧的键解析缓存失效', () async {
    final context = _Context();
    final children = List.generate(3, (_) => _View(context)..elements.add(_Element(context, 'a')));
    final keys = [0, 0, 0];
    final view = TimingKeyframeView(
      context,
      autoPlay: false,
      duration: const Duration(milliseconds: 10),
      frames: [for (var i = 0; i < 3; i++) KeyframeFrame(key: i, root: children[i])],
      elementKeyOf: (frame, view, element) {
        keys[frame.key as int]++;
        return element.id;
      },
    );
    _layoutTiming(view, LayoutReason.firstLayout);
    view.play();
    _layoutTiming(view, LayoutReason.childMounted);
    await Future<void>.delayed(Duration.zero);
    expect(view.currentMatchResult!.transitions, hasLength(1));
    context.scheduler.advanceTo(0);
    context.scheduler.advanceTo(10000);
    _layoutTiming(view, LayoutReason.childMounted);
    await Future<void>.delayed(Duration.zero);
    expect(view.currentMatchResult!.transitions, hasLength(1));
    expect(keys, [1, 1, 1]);
    expect(children.map((view) => view.layoutCalls), [1, 1, 1]);
    view.dispose();
  });

  test('空闲帧复用整帧 Picture 且子视图重绘后重新录制', () {
    final context = _Context();
    final child = _View(context)..elements.add(_Element(context, 'a'));
    final view = _timing(context, [child]);
    _layoutTiming(view, LayoutReason.firstLayout);
    expect(_record(view.dispatchDraw).drawPictureCount, 1);
    expect(_record(view.dispatchDraw).drawPictureCount, 1);
    expect(child.paintCalls, 1);
    child.repaint();
    _record(view.dispatchDraw);
    expect(child.paintCalls, 2);
    view.dispose();
  });

  test('播放中提前布局下一段目标帧', () async {
    final context = _Context();
    final children = List.generate(3, (_) => _View(context));
    final view = _timing(context, children, duration: const Duration(milliseconds: 10));
    _layoutTiming(view, LayoutReason.firstLayout);
    view.play();
    _layoutTiming(view, LayoutReason.childMounted);
    await Future<void>.delayed(Duration.zero);
    context.scheduler.advanceTo(0);
    _layoutTiming(view, LayoutReason.childMounted);
    await Future<void>.delayed(Duration.zero);
    expect(children.map((child) => child.layoutCalls), [1, 1, 1]);
    context.scheduler.advanceTo(10000);
    context.scheduler.advanceTo(20000);
    expect(view.activeFrameIndex, 1);
    expect(children.map((child) => child.layoutCalls), [1, 1, 1]);
    view.dispose();
  });

  test('Mark 重绘复用非 Mark Picture，装饰自身重绘使 Picture 失效', () {
    final context = _Context();
    final from = _Group(context)..addViewInner(_View(context), relayout: false);
    final to = _Group(context)..addViewInner(_View(context), relayout: false);
    final view = _timing(context, [from, to]);
    view.transitionTo(1);
    context.scheduler.advanceTo(0);
    context.scheduler.advanceTo(500000);
    _record(view.dispatchDraw);
    view.repaintChild(from, [const Rect.fromLTWH(10, 10, 5, 5)]);
    _record(view.dispatchDraw);
    expect(from.paintCalls, 1);
    expect(to.paintCalls, 1);
    from.repaint();
    _record(view.dispatchDraw);
    expect(from.paintCalls, 2);
    expect(to.paintCalls, 1);
    view.dispose();
  });

  test('等待布局时挂起同一节点并由就绪通知唤醒', () async {
    final context = _Context();
    final target = _View(context)..ready = false;
    final view = _timing(context, [_View(context), _View(context), target]);
    view.play();
    final node = context.scheduler.nodes.single;
    context.scheduler.advanceTo(0);
    context.scheduler.advanceTo(1000000);
    expect(context.scheduler.suspended, contains(node));
    target.ready = true;
    target.changed();
    await Future<void>.delayed(Duration.zero);
    expect(context.scheduler.suspended, isEmpty);
    expect(context.scheduler.nodes.single, same(node));
    expect(context.scheduler.addedCount, 1);
    view.dispose();
  });

  test('绘制期间主动请求下一帧的装饰不会被冻结在 Picture 缓存中', () {
    final context = _Context();
    final from = _AnimatedGroup(context)..addViewInner(_View(context), relayout: false);
    final to = _Group(context)..addViewInner(_View(context), relayout: false);
    final view = _timing(context, [from, to]);
    view.transitionTo(1);
    context.scheduler.advanceTo(0);
    context.scheduler.advanceTo(500000);
    _record(view.dispatchDraw);
    _record(view.dispatchDraw);
    expect(from.paintCalls, 2);
    expect(to.paintCalls, 1);
    view.dispose();
  });

  test('标签任务在快照变化后更新且不重录装饰', () async {
    final context = _Context();
    final a = _View(context)..elements.add(_Element(context, 'a'));
    final b = _View(context)..elements.add(_Element(context, 'a'));
    final from = _Group(context)..addViewInner(a, relayout: false);
    final to = _Group(context)..addViewInner(b, relayout: false);
    final view = _timing(context, [from, to]);
    view.transitionTo(1);
    context.scheduler.advanceTo(0);
    context.scheduler.advanceTo(500000);
    expect(_record(view.dispatchDraw).drawParagraphCount, 0);
    b.elements.single.labels.add(Text2(text: '新增标签', alignPoint: const Offset(20, 20)));
    b.changed();
    await Future<void>.delayed(Duration.zero);
    expect(_record(view.dispatchDraw).drawParagraphCount, 1);
    expect(from.paintCalls, 1);
    expect(to.paintCalls, 1);
    view.dispose();
  });

  test('往返复用两个有向场景和已经准备的插值器', () {
    final context = _Context();
    final a = _View(context)..elements.addAll(_measuredElements(context, 100, 10));
    final b = _View(context)..elements.addAll(_measuredElements(context, 100, 20));
    final view = _timing(
      context,
      [a, b],
      direction: KeyframeDirection.alternate,
      iterationCount: 4,
      duration: const Duration(milliseconds: 10),
    );
    _MeasuredRect.reset();
    view.play();
    context.scheduler.advanceTo(0);
    final results = <KeyframeMatchResult<KeyframeVisualElement>?>[];
    final preparations = <int>[];
    for (var step = 0; step < 4; step++) {
      context.scheduler.advanceTo(step * 10000 + 5000);
      results.add(view.currentMatchResult);
      _record(view.dispatchDraw);
      preparations.add(_MeasuredRect.preparations);
    }
    expect(preparations, [100, 200, 200, 200]);
    expect(results[2], same(results[0]));
    expect(results[3], same(results[1]));
    expect(context.scheduler.addedCount, 1);
    view.dispose();
  });

  test('数据通知和帧资源淘汰会使准备场景缓存失效', () async {
    final context = _Context();
    final a = _View(context)..elements.addAll(_measuredElements(context, 1, 10));
    final b = _View(context)..elements.addAll(_measuredElements(context, 1, 20));
    final view = _timing(context, [a, b]);
    view.transitionTo(1);
    final original = view.currentMatchResult;
    a.changed();
    await Future<void>.delayed(Duration.zero);
    expect(view.currentMatchResult, isNot(same(original)));
    view.dispose();

    final children = [
      for (var i = 0; i < 3; i++) _View(context)..elements.addAll(_measuredElements(context, 1, 10.0 + i * 10)),
    ];
    final sequence = _timing(context, children, iterationCount: 2, duration: const Duration(milliseconds: 10));
    sequence.play();
    context.scheduler.advanceTo(0);
    context.scheduler.advanceTo(5000);
    final first = sequence.currentMatchResult;
    for (final time in [15000, 25000, 35000]) {
      context.scheduler.advanceTo(time);
      _record(sequence.dispatchDraw);
    }
    expect(sequence.currentMatchResult, isNot(same(first)));
    sequence.dispose();
  });

  test('运动中的内置矩形圆和线段直接绘制插值参数', () {
    final setup = _SceneSetup();
    final a = _Element(setup.context, 'a');
    final b = _Element(setup.context, 'a');
    final recorder = PictureRecorder();
    final canvas = _PrimitiveCanvas(Canvas(recorder));
    a.shape = RectShape.fromRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(10, 10, 20, 20), Radius.zero));
    b.shape = RectShape.fromRRect(
      RRect.fromRectAndRadius(const Rect.fromLTRB(20, 30, 40, 50), const Radius.circular(10)),
    );
    setup.scene([a], [b]).draw(canvas, setup.root, 0.5);
    final rect = canvas.rects.single;
    expect(rect.outerRect, const Rect.fromLTRB(15, 20, 30, 35));
    expect(rect.tlRadiusX, 5);
    a.shape = CircleShape(center: const Offset(10, 10), radius: 5);
    b.shape = CircleShape(center: const Offset(30, 30), radius: 15);
    setup.scene([a], [b]).draw(canvas, setup.root, 0.25);
    expect(canvas.circles.single, (const Offset(15, 15), 7.5));
    a.shape = LineShape(const Offset(10, 10), const Offset(20, 20));
    b.shape = LineShape(const Offset(30, 20), const Offset(40, 40));
    a.style = b.style = const PaintStyle.stroke(strokeWidth: 2);
    setup.scene([a], [b]).draw(canvas, setup.root, 0.25);
    expect(canvas.lines.single, (const Offset(15, 12.5), const Offset(25, 25)));
    expect(canvas.pathCalls, 0);
    recorder.endRecording().dispose();
    a.dispose();
    b.dispose();
  });

  test('一千个运动矩形不产生形变路径', () {
    final setup = _SceneSetup();
    final a = [for (var i = 0; i < 1000; i++) _Element(setup.context, '$i')];
    final b = [
      for (var i = 0; i < 1000; i++)
        _Element(setup.context, '$i')..shape = RectShape(left: 20, top: 20, right: 30, bottom: 30),
    ];
    final counter = _record((canvas) => setup.scene(a, b).draw(canvas, setup.root, 0.5));
    expect(counter.drawRRectCount, 1000);
    expect(counter.drawPathCount, 0);
    for (final element in a.followedBy(b)) {
      element.dispose();
    }
  });

  test('原生参数绘制保留填充描边重叠时的整体透明度', () async {
    final setup = _SceneSetup();
    final a = _Element(setup.context, 'a')..shape.alpha = 0.5;
    final b = _Element(setup.context, 'a')..shape = RectShape(left: 20, top: 10, right: 30, bottom: 20);
    b.shape.alpha = 0.5;
    a.style = b.style = const PaintStyle(fillColor: Color(0xFFFF0000), strokeColor: Color(0xFF0000FF), strokeWidth: 4);
    final recorder = PictureRecorder();
    final counter = CanvasCounter();
    setup.scene([a], [b]).draw(Canvas2.from(() {}, Canvas(recorder), counter: counter), setup.root, 0.5);
    expect(counter.drawRRectCount, 2);
    expect(counter.saveLayerCount, 1);
    final picture = recorder.endRecording();
    final result = await picture.toImage(50, 50);
    final bytes = (await result.toByteData(format: ImageByteFormat.rawRgba))!;
    expect(bytes.getUint8((15 * 50 + 16) * 4 + 3), closeTo(128, 1));
    result.dispose();
    picture.dispose();
    a.dispose();
    b.dispose();
  });

  test('渐变阴影和虚线继续使用通用路径', () {
    final setup = _SceneSetup();
    final a = _Element(setup.context, 'a');
    final b = _Element(setup.context, 'a')..shape = RectShape(left: 20, top: 20, right: 30, bottom: 30);
    for (final style in [
      const PaintStyle.fill(fillGradient: fw.LinearGradient(colors: [Color(0xFFFF0000), Color(0xFF0000FF)])),
      const PaintStyle.fill(fillColor: Color(0xFFFF0000), shadow: [fw.BoxShadow(blurRadius: 2)]),
    ]) {
      a.style = b.style = style;
      final counter = _record((canvas) => setup.scene([a], [b]).draw(canvas, setup.root, 0.5));
      expect(counter.drawRRectCount, 0);
      expect(counter.drawPathCount, greaterThan(0));
    }
    a.style = b.style = const PaintStyle.stroke(strokeWidth: 2);
    a.shape.dash = b.shape.dash = [2, 1];
    final dashed = _record((canvas) => setup.scene([a], [b]).draw(canvas, setup.root, 0.5));
    expect(dashed.drawRRectCount, 0);
    expect(dashed.drawPathCount, greaterThan(0));
    a.dispose();
    b.dispose();
  });

  test('空间索引跳过一万个完全不可见任务的逐元素状态读取', () {
    final setup = _SceneSetup();
    final a = _indexedElements(setup.context, 10000, 500);
    final b = _indexedElements(setup.context, 10000, 600);
    final scene = setup.scene(a, b);
    for (final progress in [0.25, 0.5, 0.75]) {
      _IndexElement.reads = 0;
      final counter = _record((canvas) => scene.draw(canvas, setup.root, progress));
      expect(_IndexElement.reads, 0);
      expect(counter.drawPathCount + counter.drawRRectCount, 0);
    }
    for (final element in a.followedBy(b)) {
      element.dispose();
    }
  });

  test('稀疏候选恢复原绘制顺序并保留没有安全边界的任务', () {
    final setup = _SceneSetup();
    final a = _indexedElements(setup.context, 600, 500);
    final b = _indexedElements(setup.context, 600, 600);
    for (final index in [10, 300, 590]) {
      a[index].shape = RectShape(left: 10, top: 10, right: 20, bottom: 20);
      b[index].shape = RectShape(left: 20, top: 10, right: 30, bottom: 20);
      a[index].style = b[index].style = PaintStyle.fill(fillColor: Color(0xFF000000 | index));
    }
    a[599].shape = _UnboundedRect(500);
    b[599].shape = _UnboundedRect(600);
    final recorder = PictureRecorder();
    final canvas = _ColorCanvas(Canvas(recorder));
    setup.scene(a, b).draw(canvas, setup.root, 0.5);
    expect(canvas.colors, [10, 300, 590]);
    recorder.endRecording().dispose();
    final counter = _record((canvas) => setup.scene(a, b).draw(canvas, setup.root, 0.5));
    expect(counter.drawPathCount, 1);
    expect(counter.drawRRectCount, 3);
    for (final element in a.followedBy(b)) {
      element.dispose();
    }
  });

  test('替换几何修改描边与平移后空间索引及时失效', () {
    final setup = _SceneSetup();
    final a = _indexedElements(setup.context, 600, 500);
    final b = _indexedElements(setup.context, 600, 600);
    final scene = setup.scene(a, b);
    expect(_record((canvas) => scene.draw(canvas, setup.root, 0.5)).drawRRectCount, 0);
    a[0].shape = RectShape(left: 10, top: 10, right: 20, bottom: 20);
    b[0].shape = RectShape(left: 20, top: 10, right: 30, bottom: 20);
    expect(_record((canvas) => scene.draw(canvas, setup.root, 0.5)).drawRRectCount, 1);
    a[0].shape = RectShape(left: 500, top: 500, right: 510, bottom: 510);
    b[0].shape = RectShape(left: 600, top: 600, right: 610, bottom: 610);
    a[0].style = b[0].style = const PaintStyle.fill(
      fillColor: Color(0xFFFF0000),
      shadow: [fw.BoxShadow(offset: Offset(-540, -540))],
    );
    expect(_record((canvas) => scene.draw(canvas, setup.root, 0.5)).drawPathCount, 2);
    a[0].style = b[0].style = const PaintStyle.fill(fillColor: Color(0xFFFF0000));
    a[0].shape.translateX = b[0].shape.translateX = -500;
    a[0].shape.translateY = b[0].shape.translateY = -500;
    expect(_record((canvas) => scene.draw(canvas, setup.root, 0.5)).drawPathCount, 1);
    for (final element in a.followedBy(b)) {
      element.dispose();
    }
  });

  test('高可见比例线性回退在数据变化后重新选择候选', () {
    final setup = _SceneSetup();
    final a = _indexedElements(setup.context, 600, 500);
    final b = _indexedElements(setup.context, 600, 600);
    for (var i = 0; i < 500; i++) {
      a[i].shape = RectShape(left: 10, top: 10, right: 20, bottom: 20);
      b[i].shape = RectShape(left: 20, top: 10, right: 30, bottom: 20);
    }
    final scene = setup.scene(a, b);
    expect(_record((canvas) => scene.draw(canvas, setup.root, 0.5)).drawRRectCount, 500);
    expect(_record((canvas) => scene.draw(canvas, setup.root, 0.75)).drawRRectCount, 500);
    for (var i = 0; i < 500; i++) {
      a[i].shape = RectShape(left: 500, top: 500, right: 510, bottom: 510);
      b[i].shape = RectShape(left: 600, top: 600, right: 610, bottom: 610);
    }
    _IndexElement.reads = 0;
    _record((canvas) => scene.draw(canvas, setup.root, 0.5));
    expect(_IndexElement.reads, 0);
    for (final element in a.followedBy(b)) {
      element.dispose();
    }
  });

  testWidgets('真实图表等待异步 Shape 后自动播放并释放隐藏帧资源', (tester) async {
    final ready = Completer<void>();
    final changed = <int>[];
    final marks = [
      for (var i = 0; i < 3; i++)
        PointMark<double>(
          coordId: 'coord-$i',
          animation: i == 1
              ? const AnimationSpec(
                  enter: AnimData(animation: FadeInAnimation(), duration: Duration(seconds: 10)),
                )
              : AnimationSpec.none,
          dataProvider: ConstDataProvider(i == 2 ? <double>[] : [0.5]),
          encoders: [
            Encoder.of(dim: Dim.x, accessor: (value, _) => value),
            Encoder.of(dim: Dim.y, accessor: (value, _) => value),
            Encoder.valueOf(dim: Dim.animationKey, value: 'point'),
          ],
          shapeBuilder: i == 1
              ? (view, spec, desc) async {
                  await ready.future;
                  return RectShape.fromRect(desc.boundary.asRect);
                }
              : null,
        ),
    ];
    final option = ChartOption(
      marks: marks,
      coord: [for (var i = 0; i < 3; i++) Cartesian(id: 'coord-$i')],
      interactions: const [],
      composition: TimingKeyframe(
        duration: const Duration(milliseconds: 200),
        onFrameChanged: changed.add,
        children: [for (var i = 0; i < 3; i++) TimingKeyframeItem(key: i, composition: CoordComposition('coord-$i'))],
      ),
    );
    final controller = ChartController();
    fw.Widget chart(double width) => fw.Directionality(
      textDirection: fw.TextDirection.ltr,
      child: fw.Align(
        alignment: fw.Alignment.topLeft,
        child: fw.SizedBox(
          width: width,
          height: 300,
          child: Chart(option, controller: controller),
        ),
      ),
    );
    await tester.pumpWidget(chart(400));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final view = _findTiming(controller.context!.viewManager.rootView!);
    expect(view.isPlaying, isTrue);
    expect(view.currentMatchResult, isNull);
    expect(view.activeFrameIndex, 0);
    final hidden = controller.context!.viewManager.markViewMap[marks[2]]!;
    expect(hidden.hasSize, false);
    ready.complete();
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final oldResult = view.currentMatchResult;
    expect(oldResult!.transitions, hasLength(1));
    await tester.pumpWidget(chart(600));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(view.currentMatchResult, isNot(same(oldResult)));
    await tester.pumpAndSettle(const Duration(milliseconds: 16));
    expect(view.activeFrameIndex, 2);
    expect(changed, [1, 2]);
    for (final mark in marks.take(2)) {
      final oldView = controller.context!.viewManager.markViewMap[mark]!;
      expect(oldView.getAllElements(), isEmpty);
      expect(controller.context!.dataManager.markNodes(mark).single.shape, isA<EmptyShape>());
    }
    final original = controller.context!.dataManager.markNodes(marks.first).single;
    view.showFrame(0);
    await tester.pumpAndSettle(const Duration(milliseconds: 16));
    expect(controller.context!.dataManager.markNodes(marks.first).single, same(original));
    expect(original.shape, isNot(isA<EmptyShape>()));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const fw.SizedBox.shrink());
    controller.dispose();
  });
}

TimingKeyframeView _findTiming(ViewNode node) {
  if (node is TimingKeyframeView) return node;
  return _findTiming((node as ViewGroupNode).children.first);
}

CanvasCounter _record(void Function(Canvas2) draw) {
  final recorder = PictureRecorder();
  final counter = CanvasCounter();
  draw(Canvas2.from(() {}, Canvas(recorder), counter: counter));
  recorder.endRecording().dispose();
  return counter;
}

TimingKeyframeView _timing(
  _Context context,
  List<ViewNode> roots, {
  KeyframeLayerKeyResolver layerKeyOf = defaultKeyframeLayerKey,
  Duration duration = const Duration(seconds: 1),
  fw.Curve curve = fw.Curves.easeInOutSine,
  KeyframeDirection direction = KeyframeDirection.normal,
  int? iterationCount = 1,
  void Function(int)? onFrameChanged,
}) => TimingKeyframeView(
  context,
  autoPlay: false,
  layerKeyOf: layerKeyOf,
  duration: duration,
  curve: curve,
  direction: direction,
  iterationCount: iterationCount,
  onFrameChanged: onFrameChanged,
  frames: [for (var i = 0; i < roots.length; i++) KeyframeFrame(key: i, root: roots[i])],
);

KeyframeVisualItem<KeyframeVisualElement> _item(
  KeyframeFrame frame,
  MarkView view,
  _Element element, [
  Object? group,
]) => KeyframeVisualItem(
  value: KeyframeVisualElement(frame: frame, view: view, element: element),
  scopeKey: 0,
  key: element.id,
  groupKey: group,
);

class _SceneSetup {
  final context = _Context();
  late final root = ViewNode(context);
  late final view = _View(context);
  late final frame = KeyframeFrame(key: 'frame', root: root);

  KeyframeTransitionScene scene(List<_Element> from, List<_Element> to, {Object? sourceGroup, Object? targetGroup}) =>
      KeyframeTransitionScene(
        const KeyframeMatcher<KeyframeVisualElement>().match(
          [for (final element in from) _item(frame, view, element, sourceGroup)],
          [for (final element in to) _item(frame, view, element, targetGroup)],
        ),
      );
}

class _Context extends Fake implements Context {
  final scheduler = _Scheduler();

  @override
  AnimScheduler get animScheduler => scheduler;
}

class _Scheduler extends Fake implements SuspendableAnimScheduler {
  final nodes = <AnimNode>[];
  final suspended = <AnimNode>{};
  int addedCount = 0;

  @override
  void addAnimation(AnimNode node) {
    addedCount++;
    nodes.add(node);
  }

  void advanceTo(int micros) {
    for (final node in nodes.toList(growable: false)) {
      if (!nodes.contains(node) || suspended.contains(node)) continue;
      node.advanceFrame(micros);
      if (node.isFinished && nodes.remove(node)) node.dispose();
    }
  }

  @override
  void removeAnimation(AnimNode node) {
    suspended.remove(node);
    nodes.remove(node);
    node.dispose();
  }

  @override
  void suspendAnimation(AnimNode node) => suspended.add(node);

  @override
  void resumeAnimation(AnimNode node) => suspended.remove(node);
}

void _layoutTiming(TimingKeyframeView view, LayoutReason reason) {
  view.measure(reason, const MeasureSpec.exactly(200), const MeasureSpec.exactly(200));
  view.layout(reason, 0, 0, 200, 200);
}

List<_Element> _measuredElements(_Context context, int count, double offset) => [
  for (var i = 0; i < count; i++) _Element(context, '$i')..shape = _MeasuredRect(offset),
];

class _MeasuredRect extends RectShape {
  static int preparations = 0;
  static int samples = 0;

  _MeasuredRect(double offset) : super(left: offset, top: offset, right: offset + 10, bottom: offset + 10);

  static void reset() {
    preparations = 0;
    samples = 0;
  }

  @override
  Path? Function(double) prepareLerp(covariant _MeasuredRect end) {
    preparations++;
    return super.prepareLerp(end);
  }

  @override
  Path? lerp(covariant _MeasuredRect end, double t) {
    samples++;
    return super.lerp(end, t);
  }
}

class _UnboundedRect extends RectShape {
  _UnboundedRect(double offset) : super(left: offset, top: offset, right: offset + 10, bottom: offset + 10);

  @override
  Rect? morphBoundsTo(Shape end) => null;

  @override
  bool hasSameMorphGeometry(Shape end) => false;

  @override
  Path? lerp(covariant _UnboundedRect end, double t) => Path()..addRect(const Rect.fromLTWH(10, 10, 10, 10));
}

class _PathClippedView extends _View {
  final Path path;

  _PathClippedView(super.context, this.path) {
    setBounds(const Offset(10, 0), const Size(200, 200));
  }

  @override
  Clipper get clipper => PathClipper(path);
}

class _LabelReadElement extends _Element {
  static int reads = 0;
  List<Text2> _labels = [];

  _LabelReadElement(super.context, super.id);

  @override
  List<Text2> get labels {
    reads++;
    return _labels;
  }

  @override
  set labels(List<Text2> value) => _labels = value;
}

class _Mark extends Fake implements Mark {
  @override
  Color? get backgroundColor => null;
}

class _View extends MarkView<Mark> {
  final String layerKey;
  final elements = <MarkElement>[];
  int paintCalls = 0;
  int layoutCalls = 0;
  bool ready = true;

  _View(Context context, {this.layerKey = ''}) : super(context, _Mark()) {
    setBounds(Offset.zero, const Size(200, 200));
  }

  @override
  bool get isKeyframeReady => ready && super.isKeyframeReady;

  void changed() => notifyKeyframeChanged();

  @override
  Clipper get clipper => RectClipper(const Rect.fromLTWH(0, 0, 200, 200));

  @override
  void onDrawBackground(Canvas2 canvas) {}

  @override
  void onDraw(Canvas2 canvas) => paintCalls++;

  @override
  void onLayout(LayoutReason reason, bool changed, Rect bounds) => layoutCalls++;

  @override
  Iterable<MarkElement> getAllElements() => elements;

  @override
  void dispose() {
    for (final element in elements) {
      element.dispose();
    }
    super.dispose();
  }
}

class _Group extends ViewGroupNode {
  int paintCalls = 0;

  _Group(super.context) {
    setBounds(Offset.zero, const Size(200, 200));
  }

  @override
  void onDraw(Canvas2 canvas) => paintCalls++;
}

class _AnimatedGroup extends _Group {
  _AnimatedGroup(super.context);

  @override
  void onDraw(Canvas2 canvas) {
    super.onDraw(canvas);
    canvas.repaintCall();
  }
}

class _Coord extends GridCoordView {
  _Coord(Context context) : super(context, Cartesian());

  @override
  Offset get contentScale => const Offset(2, 2);

  @override
  Offset get contentTranslation => const Offset(5, 7);
}

class _LabelMark extends Fake implements Mark {
  @override
  DataLabel? get label => null;

  @override
  bool get clip => false;
}

class _Element extends MarkElement {
  @override
  final String id;

  _Element(Context context, this.id) : super(context) {
    shape = RectShape(left: 10, top: 10, right: 20, bottom: 20);
    style = const PaintStyle.fill(fillColor: Color(0xFFFF0000));
  }

  @override
  final Mark mark = _LabelMark();

  @override
  TooltipItem? buildTooltipItem(MarkView view, Tooltip tooltip) => null;

  @override
  PaintStyle onSyncStyle() => style;
}

class _PreparedPath extends Shape with ShapeMixin {
  Path path;
  int preparations = 0;

  _PreparedPath(this.path);

  void update(Path value) {
    path = value;
    rebuild();
  }

  @override
  Path? Function(double) prepareLerp(covariant _PreparedPath end) {
    preparations++;
    final morph = preparePathMorph(end);
    return (t) => morph?.lerp(t);
  }

  @override
  Path getPath() => path;

  @override
  Boundary onBoundary() => RectBoundary.fromRect(path.getBounds());

  @override
  List<Curve?> onBuildSegments() => [];

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) => path.contains(point);

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, double animateT) {}
}

class _PathCanvas extends Canvas2 {
  final bounds = <Rect>[];

  _PathCanvas(Canvas canvas) : super.from(() {}, canvas);

  @override
  void drawPath(Path path, Paint paint) {
    bounds.add(path.transform(getTransform()).getBounds());
    super.drawPath(path, paint);
  }

  @override
  void drawRRect(RRect rect, Paint paint) {
    bounds.add((Path()..addRRect(rect)).transform(getTransform()).getBounds());
    super.drawRRect(rect, paint);
  }
}

class _ClipNode extends ViewNode {
  Rect? localClip;

  _ClipNode(super.context) {
    setBounds(const Offset(50, 60), const Size(10, 10));
  }

  @override
  Clipper get clipper => RectClipper(const Rect.fromLTWH(0, 0, 10, 10));

  @override
  void onDraw(Canvas2 canvas) => localClip = canvas.getLocalClipBounds();
}

class _ColorCanvas extends Canvas2 {
  final colors = <int>[];

  _ColorCanvas(Canvas canvas) : super.from(() {}, canvas);

  @override
  void drawRRect(RRect rect, Paint paint) {
    colors.add(paint.color.toARGB32() & 0x00FFFFFF);
    super.drawRRect(rect, paint);
  }
}

List<_IndexElement> _indexedElements(_Context context, int count, double offset) => [
  for (var i = 0; i < count; i++)
    _IndexElement(context, '$i')
      ..drawOrder = i
      ..shape = RectShape(left: offset, top: offset, right: offset + 10, bottom: offset + 10),
];

class _IndexElement extends _Element {
  static int reads = 0;
  bool _removed = false;

  _IndexElement(super.context, super.id);

  @override
  bool get removed {
    reads++;
    return _removed;
  }

  @override
  set removed(bool value) => _removed = value;
}

class _PrimitiveCanvas extends _PathCanvas {
  final rects = <RRect>[];
  final circles = <(Offset, double)>[];
  final lines = <(Offset, Offset)>[];
  int pathCalls = 0;

  _PrimitiveCanvas(super.canvas);

  @override
  void drawPath(Path path, Paint paint) {
    pathCalls++;
    super.drawPath(path, paint);
  }

  @override
  void drawRRect(RRect rect, Paint paint) {
    rects.add(rect);
    super.drawRRect(rect, paint);
  }

  @override
  void drawCircle(Offset center, double radius, Paint paint) {
    circles.add((center, radius));
    super.drawCircle(center, radius, paint);
  }

  @override
  void drawLine(Offset start, Offset end, Paint paint) {
    lines.add((start, end));
    super.drawLine(start, end, paint);
  }
}
