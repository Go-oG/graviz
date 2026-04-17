import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' hide Element;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide isTrue;
import 'package:quiver/collection.dart';

class _FakeContext extends Fake implements Context {
  @override
  bool isDisposed = false;

  @override
  late GestureDispatcher gestureDispatcher;

  @override
  late ViewManager viewManager;
}

class _DummyHitTestTarget extends Fake implements HitTestTarget {}

class _DynamicPriorityNode extends GestureNode {
  Priority currentPriority;

  _DynamicPriorityNode(this.currentPriority, {super.hintFun});

  @override
  Priority get priority => currentPriority;
}

class _TestViewWithGesture extends ViewNode with ViewGestureMixin {
  int buildNodeCount = 0;

  _TestViewWithGesture(super.context);

  @override
  GestureNode onBuildGestureNode() {
    buildNodeCount++;
    return super.onBuildGestureNode();
  }
}

class _TestInteraction extends Interaction {
  int tapCount = 0;

  _TestInteraction({
    super.enable = true,
    super.priority = Priority.normal,
    super.dragBehavior = GestureDragBehavior.discardOnLeave,
  }) : super(events: const [TriggerEvent.tap]);

  @override
  void onTap(Context c, GestureEvent event) {
    tapCount++;
  }

  Map<MarkView, List<Element>>? runSearchElementsOfMap(Context c, Offset pos) {
    return searchElementsOfMap(c, pos);
  }
}

class _FakeMarkView extends Fake implements MarkView {
  final Rect _box;
  final List<Element> _hits;

  _FakeMarkView(this._box, this._hits);

  @override
  bool get isInteractive => true;

  @override
  bool get hasSize => true;

  @override
  Rect get globalBox => _box;

  @override
  Offset globalToLocal(Offset offset, {bool includeScroll = true}) => offset - _box.topLeft;

  @override
  List<Element> hitTestElements(Offset localPosition) => List<Element>.of(_hits);
}

class _FakeElement extends Fake implements Element {}

class _FakeViewManager extends Fake implements ViewManager {
  @override
  final ViewNode? rootView;

  @override
  final BiMap<Mark, MarkView> markViewMap;

  _FakeViewManager({required this.rootView, required this.markViewMap});
}

class _FakeRootView extends Fake implements ViewNode {}

class _FakeMark extends Fake implements Mark {}

void main() {
  final entry = HitTestEntry(_DummyHitTestTarget());

  group('GestureConfig & GestureEvent', () {
    test('copyWith 与相等性正确工作', () {
      const base = GestureConfig();
      final modified = base.copyWith(
        enableDoubleTap: true,
        dragSlopSquared: 25.0,
        doubleTapSlopSquared: 1600.0,
        onlyPrimaryButton: false,
      );

      expect(modified.enableDoubleTap, isTrue);
      expect(modified.dragSlopSquared, 25.0);
      expect(modified.doubleTapSlopSquared, 1600.0);
      expect(modified.onlyPrimaryButton, isFalse);
      expect(modified.enableScroll, base.enableScroll);
      expect(modified == base, isFalse);
      expect(modified == modified.copyWith(), isTrue);
      expect(modified.hashCode, modified.copyWith().hashCode);
    });

    test('GestureEvent.localDelta 优先返回显式 delta 覆写', () {
      const rawScroll = PointerScrollEvent(
        position: Offset(10, 20),
        scrollDelta: Offset(0, -12),
      );
      final event = GestureEvent(
        type: GestureType.scrollMove,
        rawEvent: rawScroll,
        delta: rawScroll.scrollDelta,
      );
      expect(event.delta, const Offset(0, -12));
      expect(event.localDelta, const Offset(0, -12));
    });
  });

  group('GestureHandler 状态机与手势识别', () {
    testWidgets('dragSlop 内微抖不取消单击与长按，超出阈值才进入拖拽', (tester) async {
      final ctx = _FakeContext();
      final dispatcher = GestureDispatcher(
        const GestureConfig(
          enableLongPress: true,
          longPressAckTime: 40,
          dragSlopSquared: 9.0,
          longPressMaxDistanceSquared: 25,
        ),
      );
      final log = <String>[];
      final node = GestureNode(hintFun: (_, _) => true)
        ..registerTap((_, _) => log.add('tap'))
        ..registerLongPress(
          (_, _) => log.add('lpStart'),
          (_, _) => log.add('lpMove'),
          (_) => log.add('lpEnd'),
        )
        ..registerScroll(
          (_, _) => log.add('scrollStart'),
          (_, _) => log.add('scrollMove'),
          (_, _) => log.add('scrollEnd'),
        );
      dispatcher.addGestureNode(node);

      // 1. 在 slop 内移动 2px 后抬起，应识别为 tap 而非 scroll
      dispatcher.dispatchGestureEvent(ctx, const PointerDownEvent(pointer: 1, position: Offset(10, 10)), entry);
      dispatcher.dispatchGestureEvent(ctx, const PointerMoveEvent(pointer: 1, position: Offset(12, 10), delta: Offset(2, 0)), entry);
      dispatcher.dispatchGestureEvent(ctx, const PointerUpEvent(pointer: 1, position: Offset(12, 10)), entry);
      expect(log, ['tap']);

      // 2. 在 slop 内微抖并持续按住超过 longPressAckTime，应触发长按
      log.clear();
      dispatcher.dispatchGestureEvent(ctx, const PointerDownEvent(pointer: 2, position: Offset(10, 10)), entry);
      dispatcher.dispatchGestureEvent(ctx, const PointerMoveEvent(pointer: 2, position: Offset(12, 11), delta: Offset(2, 1)), entry);
      await tester.pump(const Duration(milliseconds: 65));
      expect(log, ['lpStart']);

      // 3. 默认 bypassScrollEventAfterLongPress == false：长按后移动应先结束长按再开始拖拽
      dispatcher.dispatchGestureEvent(ctx, const PointerMoveEvent(pointer: 2, position: Offset(30, 11), delta: Offset(18, 0)), entry);
      dispatcher.dispatchGestureEvent(ctx, const PointerUpEvent(pointer: 2, position: Offset(30, 11)), entry);
      expect(log, ['lpStart', 'lpEnd', 'scrollStart', 'scrollEnd']);

      dispatcher.dispose();
    });

    testWidgets('onlyPrimaryButton 过滤右键与中键', (tester) async {
      final ctx = _FakeContext();
      final dispatcher = GestureDispatcher(const GestureConfig(onlyPrimaryButton: true));
      var tapCount = 0;
      final node = GestureNode(hintFun: (_, _) => true)..registerTap((_, _) => tapCount++);
      dispatcher.addGestureNode(node);

      // 右键按下抬起应被忽略
      dispatcher.dispatchGestureEvent(
        ctx,
        const PointerDownEvent(pointer: 1, kind: PointerDeviceKind.mouse, buttons: kSecondaryButton, position: Offset(10, 10)),
        entry,
      );
      dispatcher.dispatchGestureEvent(
        ctx,
        const PointerUpEvent(pointer: 1, kind: PointerDeviceKind.mouse, position: Offset(10, 10)),
        entry,
      );
      expect(tapCount, 0);

      // 左键应正常触发
      dispatcher.dispatchGestureEvent(
        ctx,
        const PointerDownEvent(pointer: 2, kind: PointerDeviceKind.mouse, buttons: kPrimaryButton, position: Offset(10, 10)),
        entry,
      );
      dispatcher.dispatchGestureEvent(
        ctx,
        const PointerUpEvent(pointer: 2, kind: PointerDeviceKind.mouse, position: Offset(10, 10)),
        entry,
      );
      expect(tapCount, 1);

      dispatcher.dispose();
    });

    testWidgets('双击超时不破坏新按压的长按状态，且超距离第二次点击不吞掉前一次单击', (tester) async {
      final ctx = _FakeContext();
      final dispatcher = GestureDispatcher(
        const GestureConfig(
          enableDoubleTap: true,
          enableLongPress: true,
          ignoreTapOnDoubleTap: true,
          doubleTapAckTime: 40,
          longPressAckTime: 80,
          doubleTapSlopSquared: 100.0,
        ),
      );
      final log = <String>[];
      final node = GestureNode(hintFun: (_, _) => true)
        ..registerTap((_, e) => log.add('tap:${e.position.dx.toInt()}'))
        ..registerDoubleTap((_, _) => log.add('doubleTap'))
        ..registerLongPress(
          (_, _) => log.add('lpStart'),
          (_, _) {},
          (_) => log.add('lpEnd'),
        );
      dispatcher.addGestureNode(node);

      // 场景 A：快速点击两个相距很远的点，两次单击都应送达
      dispatcher.dispatchGestureEvent(ctx, const PointerDownEvent(pointer: 1, position: Offset(10, 10)), entry);
      dispatcher.dispatchGestureEvent(ctx, const PointerUpEvent(pointer: 1, position: Offset(10, 10)), entry);
      dispatcher.dispatchGestureEvent(ctx, const PointerDownEvent(pointer: 2, position: Offset(200, 10)), entry);
      dispatcher.dispatchGestureEvent(ctx, const PointerUpEvent(pointer: 2, position: Offset(200, 10)), entry);
      expect(log, ['tap:10']);
      await tester.pump(const Duration(milliseconds: 60));
      expect(log, ['tap:10', 'tap:200']);

      // 场景 B：单击后立刻按住不放准备长按，doubleTapTimer 到期只补发前一次 tap，不得打断长按
      log.clear();
      dispatcher.dispatchGestureEvent(ctx, const PointerDownEvent(pointer: 3, position: Offset(10, 10)), entry);
      dispatcher.dispatchGestureEvent(ctx, const PointerUpEvent(pointer: 3, position: Offset(10, 10)), entry);
      dispatcher.dispatchGestureEvent(ctx, const PointerDownEvent(pointer: 4, position: Offset(10, 10)), entry);
      await tester.pump(const Duration(milliseconds: 110));
      expect(log, ['tap:10', 'lpStart']);

      dispatcher.dispatchGestureEvent(ctx, const PointerUpEvent(pointer: 4, position: Offset(10, 10)), entry);
      expect(log, ['tap:10', 'lpStart', 'lpEnd']);

      dispatcher.dispose();
    });

    testWidgets('拖拽中落第二指先收尾拖拽再进入缩放；缩放中落第三指收尾缩放；双指旋转基准对齐无跳变', (tester) async {
      final ctx = _FakeContext();
      final dispatcher = GestureDispatcher(const GestureConfig(dragSlopSquared: 4.0));
      final log = <String>[];
      double? lastScale;
      double? lastRotation;
      final node = GestureNode(hintFun: (_, _) => true)
        ..registerScroll(
          (_, _) => log.add('scrollStart'),
          (_, _) => log.add('scrollMove'),
          (_, _) => log.add('scrollEnd'),
        )
        ..registerZoom(
          (_, _) => log.add('zoomStart'),
          (_, e) {
            log.add('zoomUpdate');
            lastScale = e.scale;
            lastRotation = e.rotation;
          },
          (_) => log.add('zoomEnd'),
        );
      dispatcher.addGestureNode(node);

      // 第一指按下并拖动 20px 进入 moveStart
      dispatcher.dispatchGestureEvent(ctx, const PointerDownEvent(pointer: 1, position: Offset(0, 0)), entry);
      dispatcher.dispatchGestureEvent(ctx, const PointerMoveEvent(pointer: 1, position: Offset(20, 0), delta: Offset(20, 0)), entry);
      expect(log, ['scrollStart']);

      // 第二指落下：应先结束拖拽，再等待移动进入 zoomStart -> zooming
      dispatcher.dispatchGestureEvent(ctx, const PointerDownEvent(pointer: 2, position: Offset(30, 0)), entry);
      expect(log, ['scrollStart', 'scrollEnd']);

      // 双指初始位置 (20, 0) 和 (30, 0)，距离 = 10；第一次移动仅触发 zoomStart 并同时对齐双指 startOffset
      dispatcher.dispatchGestureEvent(ctx, const PointerMoveEvent(pointer: 2, position: Offset(40, 0), delta: Offset(10, 0)), entry);
      expect(log, ['scrollStart', 'scrollEnd', 'zoomStart']);

      // 现在基准是 (20, 0) 与 (40, 0)，距离 20；将第二指旋转 90° 顺时针并放大 2 倍 -> (20, 40)，距离 40
      dispatcher.dispatchGestureEvent(ctx, const PointerMoveEvent(pointer: 2, position: Offset(20, 40), delta: Offset(-20, 40)), entry);
      expect(lastScale, closeTo(2.0, 1e-6));
      expect(lastRotation, closeTo(math.pi / 2, 1e-6));

      // 第三指落下应干净触发 zoomEnd
      dispatcher.dispatchGestureEvent(ctx, const PointerDownEvent(pointer: 3, position: Offset(50, 50)), entry);
      expect(log.last, 'zoomEnd');

      dispatcher.dispose();
    });

    testWidgets('VelocityTracker 按指针隔离，快速拖拽后紧接静止拖拽不继承陈旧速度', (tester) async {
      final ctx = _FakeContext();
      final dispatcher = GestureDispatcher(const GestureConfig(dragSlopSquared: 4.0));
      final velocities = <Velocity>[];
      final node = GestureNode(hintFun: (_, _) => true)
        ..registerScroll((_, _) {}, (_, _) {}, (_, e) => velocities.add(e.velocity));
      dispatcher.addGestureNode(node);

      // 第一次快速拖拽（20ms 内移动 200px）
      dispatcher.dispatchGestureEvent(
        ctx,
        const PointerDownEvent(pointer: 1, timeStamp: Duration(milliseconds: 100), position: Offset(0, 0)),
        entry,
      );
      dispatcher.dispatchGestureEvent(
        ctx,
        const PointerMoveEvent(pointer: 1, timeStamp: Duration(milliseconds: 110), position: Offset(100, 0), delta: Offset(100, 0)),
        entry,
      );
      dispatcher.dispatchGestureEvent(
        ctx,
        const PointerMoveEvent(pointer: 1, timeStamp: Duration(milliseconds: 120), position: Offset(200, 0), delta: Offset(100, 0)),
        entry,
      );
      dispatcher.dispatchGestureEvent(
        ctx,
        const PointerUpEvent(pointer: 1, timeStamp: Duration(milliseconds: 120), position: Offset(200, 0)),
        entry,
      );
      expect(velocities.length, 1);
      expect(velocities.first.pixelsPerSecond.dx, greaterThan(1000));

      // 10ms 后开启第二次慢速/反向小拖拽，不应继承第一次的高正向速度
      dispatcher.dispatchGestureEvent(
        ctx,
        const PointerDownEvent(pointer: 2, timeStamp: Duration(milliseconds: 130), position: Offset(200, 0)),
        entry,
      );
      dispatcher.dispatchGestureEvent(
        ctx,
        const PointerMoveEvent(pointer: 2, timeStamp: Duration(milliseconds: 140), position: Offset(190, 0), delta: Offset(-10, 0)),
        entry,
      );
      dispatcher.dispatchGestureEvent(
        ctx,
        const PointerUpEvent(pointer: 2, timeStamp: Duration(milliseconds: 140), position: Offset(190, 0)),
        entry,
      );
      expect(velocities.length, 2);
      expect(velocities.last.pixelsPerSecond.dx, lessThanOrEqualTo(0));

      dispatcher.dispose();
    });

    test('支持触控板 PointerPanZoom 与 PointerScaleEvent', () {
      final ctx = _FakeContext();
      final dispatcher = GestureDispatcher(const GestureConfig());
      final log = <String>[];
      final scales = <double>[];
      final scrollDeltas = <Offset>[];
      final node = GestureNode(hintFun: (_, _) => true)
        ..registerScroll((_, _) => log.add('sStart'), (_, e) => scrollDeltas.add(e.localDelta), (_, _) => log.add('sEnd'))
        ..registerZoom(
          (_, _) => log.add('zStart'),
          (_, e) => scales.add(e.scale),
          (_) => log.add('zEnd'),
        );
      dispatcher.addGestureNode(node);

      // 触控板双指平移
      dispatcher.dispatchGestureEvent(ctx, const PointerPanZoomStartEvent(pointer: 10, position: Offset(50, 50)), entry);
      dispatcher.dispatchGestureEvent(
        ctx,
        const PointerPanZoomUpdateEvent(pointer: 10, position: Offset(50, 50), pan: Offset(12, -8), panDelta: Offset(12, -8)),
        entry,
      );
      dispatcher.dispatchGestureEvent(ctx, const PointerPanZoomEndEvent(pointer: 10, position: Offset(50, 50)), entry);
      expect(log, ['sStart', 'sEnd']);
      expect(scrollDeltas, [const Offset(12, -8)]);

      // 触控板双指缩放
      log.clear();
      dispatcher.dispatchGestureEvent(ctx, const PointerPanZoomStartEvent(pointer: 11, position: Offset(50, 50)), entry);
      dispatcher.dispatchGestureEvent(
        ctx,
        const PointerPanZoomUpdateEvent(pointer: 11, position: Offset(50, 50), scale: 1.5, rotation: 0.2),
        entry,
      );
      dispatcher.dispatchGestureEvent(ctx, const PointerPanZoomEndEvent(pointer: 11, position: Offset(50, 50)), entry);
      expect(log, ['zStart', 'zEnd']);
      expect(scales, [1.5]);

      // 离散 PointerScaleEvent
      log.clear();
      scales.clear();
      dispatcher.dispatchGestureEvent(ctx, const PointerScaleEvent(position: Offset(50, 50), scale: 2.0), entry);
      expect(log, ['zStart', 'zEnd']);
      expect(scales, [2.0]);

      dispatcher.dispose();
    });
  });

  group('GestureDispatcher 派发正确性与性能路径', () {
    test('onHoverMove 进入/更新/离开派发正确的 GestureType（hoverStart / hoverMove / hoverEnd）', () {
      final ctx = _FakeContext();
      final dispatcher = GestureDispatcher(const GestureConfig(hoverMinDistanceSquared: 0.25));
      final types = <GestureType>[];

      const box = Rect.fromLTWH(0, 0, 50, 50);
      final node = GestureNode(hintFun: (_, offset) => box.contains(offset))
        ..registerHover(
          (_, e) => types.add(e.type),
          (_, e) => types.add(e.type),
          (_, e) => types.add(e.type),
        );
      dispatcher.addGestureNode(node);

      // 1. 首次移入 -> hoverStart
      dispatcher.onHoverMove(ctx, const PointerHoverEvent(position: Offset(10, 10)));
      // 2. 亚像素抖动（<= 0.25）应被过滤
      dispatcher.onHoverMove(ctx, const PointerHoverEvent(position: Offset(10.2, 10.2)));
      // 3. 持续在区域内移动 -> 快路径 hoverMove
      dispatcher.onHoverMove(ctx, const PointerHoverEvent(position: Offset(25, 25)));
      // 4. 移出区域 -> hoverEnd
      dispatcher.onHoverMove(ctx, const PointerHoverEvent(position: Offset(80, 80)));

      expect(types, [GestureType.hoverStart, GestureType.hoverMove, GestureType.hoverEnd]);
      dispatcher.dispose();
    });

    test('captureOnStart 与 discardOnLeave 同命中时各自独立生效，移除唯一捕获节点后自动退出捕获态', () {
      final ctx = _FakeContext();
      final dispatcher = GestureDispatcher(const GestureConfig());
      final log = <String>[];
      const smallBox = Rect.fromLTWH(0, 0, 20, 20);

      final capturedNode = GestureNode(
        priority: Priority.high,
        dragBehavior: GestureDragBehavior.captureOnStart,
        hintFun: (_, offset) => smallBox.contains(offset),
      )..registerScroll(
          (_, _) => log.add('capStart'),
          (_, _) => log.add('capMove'),
          (_, _) => log.add('capEnd'),
        );

      final discardNode = GestureNode(
        priority: Priority.normal,
        dragBehavior: GestureDragBehavior.discardOnLeave,
        hintFun: (_, offset) => smallBox.contains(offset),
      )..registerScroll(
          (_, _) => log.add('disStart'),
          (_, _) => log.add('disMove'),
          (_, _) => log.add('disEnd'),
        );

      dispatcher.addGestureNode(capturedNode);
      dispatcher.addGestureNode(discardNode);

      // 在 smallBox 内起手：两者都收到 scrollStart
      dispatcher.onScrollStart(ctx, const PointerMoveEvent(position: Offset(10, 10), delta: Offset(5, 0)));
      expect(log, ['capStart', 'disStart']);

      // 移出 smallBox：capturedNode 继续收到 move，discardNode 应收到 end
      log.clear();
      dispatcher.onScrollUpdateWithDelta(ctx, const PointerMoveEvent(position: Offset(50, 50)), const Offset(40, 40));
      expect(log, ['capMove', 'disEnd']);

      // 移除 capturedNode 后再移动回到 smallBox，应恢复动态命中并触发 discardNode.scrollStart
      log.clear();
      dispatcher.removeGestureNode(capturedNode);
      dispatcher.onScrollUpdateWithDelta(ctx, const PointerMoveEvent(position: Offset(10, 10)), const Offset(-40, -40));
      expect(log, ['disStart']);

      dispatcher.dispose();
    });

    test('动态修改 priority 后重新 addGestureNode 不重复插入且按新优先级排序', () {
      final ctx = _FakeContext();
      final dispatcher = GestureDispatcher(const GestureConfig());
      final order = <String>[];

      final nodeA = _DynamicPriorityNode(Priority.low, hintFun: (_, _) => true)..registerTap((_, _) => order.add('A'));
      final nodeB = _DynamicPriorityNode(Priority.normal, hintFun: (_, _) => true)..registerTap((_, _) => order.add('B'));

      dispatcher.addGestureNode(nodeA);
      dispatcher.addGestureNode(nodeB);
      dispatcher.onTap(ctx, const PointerUpEvent(position: Offset(5, 5)));
      expect(order, ['B', 'A']);

      // 提升 nodeA 优先级并重新注册：不能出现重复 ['A', 'B', 'A']
      order.clear();
      nodeA.currentPriority = Priority.high;
      dispatcher.addGestureNode(nodeA);
      dispatcher.onTap(ctx, const PointerUpEvent(position: Offset(5, 5)));
      expect(order, ['A', 'B']);

      dispatcher.dispose();
    });

    test('回调中重入 onHoverEnd 时中断后续陈旧派发且不回写活跃节点', () {
      final ctx = _FakeContext();
      final dispatcher = GestureDispatcher(const GestureConfig());
      final log = <String>[];

      final nodeHigh = GestureNode(priority: Priority.high, hintFun: (_, _) => true)
        ..registerHover(
          (c, _) {
            log.add('highStart');
            dispatcher.onHoverEnd(c, const PointerExitEvent(position: Offset(10, 10)));
          },
          (_, _) => log.add('highMove'),
          (_, _) => log.add('highEnd'),
        );
      final nodeLow = GestureNode(priority: Priority.low, hintFun: (_, _) => true)
        ..registerHover(
          (_, _) => log.add('lowStart'),
          (_, _) => log.add('lowMove'),
          (_, _) => log.add('lowEnd'),
        );

      dispatcher.addGestureNode(nodeHigh);
      dispatcher.addGestureNode(nodeLow);

      dispatcher.onHoverMove(ctx, const PointerHoverEvent(position: Offset(10, 10)));
      expect(log, ['highStart', 'highEnd', 'lowEnd']);

      // 再次 onHoverEnd 时不应重复触发（因为活跃列表未被回写）
      log.clear();
      dispatcher.onHoverEnd(ctx, const PointerExitEvent(position: Offset(10, 10)));
      expect(log, isEmpty);

      dispatcher.dispose();
    });

    test('键盘事件按优先级派发，handled 截断且回调中注销节点不抛并发修改异常', () {
      final ctx = _FakeContext();
      final dispatcher = GestureDispatcher(const GestureConfig());
      final log = <String>[];

      late final GestureNode first;
      late final GestureNode second;

      first = GestureNode(priority: Priority.high)
        ..registerKeyDown((_, _) {
          log.add('first');
          dispatcher.removeGestureNode(first);
          return KeyEventResult.ignored;
        });
      second = GestureNode(priority: Priority.normal)
        ..registerKeyDown((_, _) {
          log.add('second');
          return KeyEventResult.handled;
        });
      final third = GestureNode(priority: Priority.low)
        ..registerKeyDown((_, _) {
          log.add('third');
          return KeyEventResult.handled;
        });

      dispatcher.addGestureNode(first);
      dispatcher.addGestureNode(second);
      dispatcher.addGestureNode(third);

      final result = dispatcher.dispatchKeyEvent(
        ctx,
        const KeyDownEvent(
          physicalKey: PhysicalKeyboardKey.arrowRight,
          logicalKey: LogicalKeyboardKey.arrowRight,
          timeStamp: Duration(milliseconds: 10),
        ),
      );
      expect(result, KeyEventResult.handled);
      expect(log, ['first', 'second']);

      dispatcher.dispose();
    });
  });

  group('ViewGestureMixin & Interaction', () {
    test('ViewGestureMixin 未布局时 hitTest 返回 false 不抛异常，未注册手势时 dispose 不懒创建节点', () {
      final ctx = _FakeContext();
      ctx.gestureDispatcher = GestureDispatcher(const GestureConfig());

      final view = _TestViewWithGesture(ctx);
      expect(view.hitTest(ctx, const Offset(5, 5)), isFalse);
      expect(view.buildNodeCount, 0);

      view.dispose();
      expect(view.buildNodeCount, 0);
      ctx.gestureDispatcher.dispose();
    });

    test('Interaction.enable 动态切换自动联动 GestureDispatcher，且透传 priority/dragBehavior', () {
      final ctx = _FakeContext();
      ctx.gestureDispatcher = GestureDispatcher(const GestureConfig());

      final interaction = _TestInteraction(
        enable: true,
        priority: Priority.high,
        dragBehavior: GestureDragBehavior.captureOnStart,
      );
      interaction.init(ctx);
      expect(interaction.priority, Priority.high);
      expect(interaction.dragBehavior, GestureDragBehavior.captureOnStart);

      ctx.gestureDispatcher.onTap(ctx, const PointerUpEvent(position: Offset(10, 10)));
      expect(interaction.tapCount, 1);

      // 运行时禁用：不再响应事件
      interaction.enable = false;
      ctx.gestureDispatcher.onTap(ctx, const PointerUpEvent(position: Offset(10, 10)));
      expect(interaction.tapCount, 1);

      // 重新启用：恢复响应
      interaction.enable = true;
      ctx.gestureDispatcher.onTap(ctx, const PointerUpEvent(position: Offset(10, 10)));
      expect(interaction.tapCount, 2);

      interaction.dispose();
      ctx.gestureDispatcher.dispose();
    });

    test('Interaction 重新绑定时只保留当前图表的手势和订阅', () {
      final first = _FakeContext()..gestureDispatcher = GestureDispatcher(const GestureConfig());
      final second = _FakeContext()..gestureDispatcher = GestureDispatcher(const GestureConfig());
      final interaction = _TestInteraction();
      final notifications = BroadcastObs<int>();
      final values = <int>[];
      addTearDown(first.gestureDispatcher.dispose);
      addTearDown(second.gestureDispatcher.dispose);
      addTearDown(notifications.dispose);

      interaction.init(first);
      interaction.addDispose(notifications.listen(values.add));
      notifications.notify(1);
      interaction.detach(first);
      expect(interaction.isDisposed, isFalse);
      notifications.notify(2);

      interaction.init(second);
      interaction.addDispose(notifications.listen(values.add));
      interaction.detach(first);
      notifications.notify(3);
      const tap = PointerUpEvent(position: Offset(10, 10));
      first.gestureDispatcher.onTap(first, tap);
      expect(interaction.tapCount, 0);
      second.gestureDispatcher.onTap(second, tap);
      expect(interaction.tapCount, 1);

      interaction.dispose();
      notifications.notify(4);
      interaction.init(second);
      second.gestureDispatcher.onTap(second, tap);
      expect(interaction.tapCount, 1);
      expect(values, [1, 3]);
    });

    test('Interaction.searchElementsOfMap 命中 List<Element> 时不抛 TypeError', () {
      final ctx = _FakeContext();
      ctx.gestureDispatcher = GestureDispatcher(const GestureConfig());
      final elem = _FakeElement();
      final markView = _FakeMarkView(const Rect.fromLTWH(0, 0, 100, 100), [elem]);
      final biMap = BiMap<Mark, MarkView>()..[_FakeMark()] = markView;
      ctx.viewManager = _FakeViewManager(
        rootView: _FakeRootView(),
        markViewMap: biMap,
      );

      final interaction = _TestInteraction();
      interaction.init(ctx);

      final hitMap = interaction.runSearchElementsOfMap(ctx, const Offset(20, 20));
      expect(hitMap, isNotNull);
      expect(hitMap![markView], [elem]);

      interaction.dispose();
      ctx.gestureDispatcher.dispose();
    });
  });
}
