import 'dart:ui';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide isTrue;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('RenderNode & BoundsMixin & DirtyArea', () {
    test('setBounds 在触发 onBoundsChange/onSizeChange 前已更新 mGlobalOffset 且支持深层平移同步', () {
      final root = ViewGroupNode(_FakeContext());
      final mid = _BoundsTrackGroup(_FakeContext());
      final leaf = _BoundsTrackNode(_FakeContext());
      root.addViewInner(mid, relayout: false, layoutParams: LayoutParams(SizeParams.exactly(50), SizeParams.exactly(50)));
      mid.addViewInner(leaf, relayout: false, layoutParams: LayoutParams(SizeParams.exactly(20), SizeParams.exactly(20)));

      root.measure(LayoutReason.firstLayout, const MeasureSpec.exactly(200), const MeasureSpec.exactly(200));
      root.layout(LayoutReason.firstLayout, 10, 20, 210, 220);

      expect(root.globalOffset, const Offset(10, 20));
      expect(mid.globalOffset, const Offset(10, 20));
      expect(mid.seenGlobalOffsetOnBoundsChange, const Offset(10, 20));
      expect(leaf.globalOffset, const Offset(10, 20));
      expect(leaf.seenGlobalOffsetOnBoundsChange, const Offset(10, 20));

      final midLayoutVersion = mid.layoutVersion;
      final leafLayoutVersion = leaf.layoutVersion;

      // 根节点仅平移（不强制布局）：mid 相对位置/尺寸不变会跳过 onLayout，但 leaf 的 globalOffset 必须同步更新
      root.layout(LayoutReason.other, 60, 100, 260, 300);
      expect(root.globalOffset, const Offset(60, 100));
      expect(mid.globalOffset, const Offset(60, 100));
      expect(leaf.globalOffset, const Offset(60, 100));
      expect(leaf.globalBox, const Rect.fromLTWH(60, 100, 20, 20));
      expect(mid.layoutVersion, midLayoutVersion);
      expect(leaf.layoutVersion, leafLayoutVersion);

      root.dispose();
    });

    test('RenderNode.draw 在抛异常时保持 Canvas save/saveLayer 栈平衡，且忽略 NaN/未布局/已销毁节点', () {
      final node = _ThrowingDrawNode(_FakeContext())..opacity = 0.5;
      final recorder = PictureRecorder();
      final raw = Canvas(recorder);
      final baseCount = raw.getSaveCount();

      // 未布局 (!hasSize) 跳过绘制
      node.draw(Canvas2.from(() {}, raw));
      expect(node.drawCalls, 0);
      expect(raw.getSaveCount(), baseCount);

      // NaN 透明度跳过绘制
      node.initBounds(const Offset(10, 20), const Size(30, 40));
      node.opacity = double.nan;
      node.draw(Canvas2.from(() {}, raw));
      expect(node.drawCalls, 0);
      expect(raw.getSaveCount(), baseCount);

      // 抛异常时 save 和 saveLayer 必须配对 restore
      node.opacity = 0.5;
      node.shouldThrow = true;
      expect(() => node.draw(Canvas2.from(() {}, raw)), throwsStateError);
      expect(raw.getSaveCount(), baseCount);

      // dispose 后跳过绘制
      node.shouldThrow = false;
      node.dispose();
      final beforeDisposeDraw = node.drawCalls;
      node.draw(Canvas2.from(() {}, raw));
      expect(node.drawCalls, beforeDisposeDraw);

      recorder.endRecording().dispose();
    });

    test('PaddingMixin setter 正确触发 paddingChange，且无尺寸时 paddingChange/scrollChange 不崩溃', () {
      final parent = _RecordingParent();
      final node = _BoundsTrackNode(_FakeContext())..parent = parent;

      // 未设置尺寸时修改 padding/scroll 不抛空指针
      node.leftPadding = 12;
      node.scrollTo(5, 8);
      expect(parent.repaintCount, 0);

      node.initBounds(Offset.zero, const Size(40, 40));
      node.setPadding(right: 6);
      expect(parent.repaintCount, 1);
      node.scrollBy(3, 4);
      expect(parent.repaintCount, 2);

      node.dispose();
    });

    test('DirtyArea 值相等与 LayoutParams.none 独立实例、wrapAll 默认 weight 一致', () {
      const a = DirtyArea.partial(dirtyList: [Rect.fromLTWH(1, 2, 3, 4)]);
      const b = DirtyArea.partial(dirtyList: [Rect.fromLTWH(1, 2, 3, 4)]);
      const c = DirtyArea.partial(dirtyList: [Rect.fromLTWH(1, 2, 3, 5)]);
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(c)));

      final lp1 = LayoutParams.none;
      final lp2 = LayoutParams.none;
      lp1.leftMargin = 99;
      expect(lp2.leftMargin, 0);
      expect(LayoutParams.wrapAll().weight, -1);
      expect(LayoutParams.matchAll().weight, -1);
    });

    test('ViewNode.measureSelfSize 遵守 atMost 上限与百分比/负值保护，layout 防御负尺寸', () {
      final node = _BoundsTrackNode(_FakeContext());
      expect(node.measureSelfSize(const MeasureSpec.atMost(80), const SizeParams.wrap(), 120), 80);
      expect(node.measureSelfSize(const MeasureSpec.atMost(80), const SizeParams.match(), 120), 80);
      expect(node.measureSelfSize(const MeasureSpec.exactly(200), SizeParams.percent(0.25), 0), 50);
      expect(node.measureSelfSize(const MeasureSpec.exactly(200), SizeParams.exactly(-10), 0), 0);

      node.layout(LayoutReason.firstLayout, 50, 60, 30, 20);
      expect(node.size, Size.zero);
      node.dispose();
    });
  });

  group('ViewGroupNode 测量、布局、zIndex 与脏区冒泡', () {
    test('onMeasure 遵守父级约束并正确扣除 padding 与 margin，onLayout 居中对齐 centerTop/centerBottom', () {
      final group = _BoundsTrackGroup(_FakeContext())
        ..setLayoutParams(LayoutParams.matchAll(leftPadding: 10, rightPadding: 10, topPadding: 5, bottomPadding: 5));

      // 空容器在 exactly 约束下应保持 exactly 尺寸而非退化为 0
      group.measure(LayoutReason.firstLayout, const MeasureSpec.exactly(200), const MeasureSpec.exactly(100));
      expect(group.size, const Size(200, 100));

      final matchChild = _BoundsTrackNode(_FakeContext());
      final centerTopChild = _BoundsTrackNode(_FakeContext());
      final centerBottomChild = _BoundsTrackNode(_FakeContext());

      group.addViewInner(
        matchChild,
        relayout: false,
        layoutParams: LayoutParams.matchAll(leftMargin: 4, rightMargin: 6, topMargin: 2, bottomMargin: 3),
      );
      group.addViewInner(
        centerTopChild,
        relayout: false,
        layoutParams: LayoutParams(SizeParams.exactly(40), SizeParams.exactly(20), gravity: Gravity.centerTop),
      );
      group.addViewInner(
        centerBottomChild,
        relayout: false,
        layoutParams: LayoutParams(SizeParams.exactly(60), SizeParams.exactly(20), gravity: Gravity.centerBottom),
      );

      group.measure(LayoutReason.forceLayout, const MeasureSpec.exactly(200), const MeasureSpec.exactly(100));
      group.layout(LayoutReason.forceLayout, 0, 0, 200, 100);

      // matchChild 宽度 = 200 - (10+10) - (4+6) = 170，高度 = 100 - (5+5) - (2+3) = 85
      expect(matchChild.size, const Size(170, 85));
      // centerTopChild 水平居中: 10 + (180 - 40)/2 = 80，顶部: 5
      expect(centerTopChild.left, 80);
      expect(centerTopChild.top, 5);
      // centerBottomChild 水平居中: 10 + (180 - 60)/2 = 70，底部: 95 - 20 = 75
      expect(centerBottomChild.left, 70);
      expect(centerBottomChild.top, 75);

      group.dispose();
    });

    test('addViewInner 去重与自动跨父摘除，addViews 合并为一次 requestLayout，zIndex 动态修改自动重排', () {
      final parent = _RecordingParent();
      final g1 = ViewGroupNode(_FakeContext())..parent = parent;
      final g2 = ViewGroupNode(_FakeContext());
      final a = _BoundsTrackNode(_FakeContext())..zIndex = 1;
      final b = _BoundsTrackNode(_FakeContext())..zIndex = 2;
      final c = _BoundsTrackNode(_FakeContext())..zIndex = 3;

      g1.addViews([a, b, c]);
      expect(parent.layoutRequests, hasLength(1));
      expect(g1.childCount, 3);

      // 重复添加不产生副本
      g1.addView(a);
      expect(g1.childCount, 3);

      // 跨父挂载自动从 g1 摘除
      g2.addView(b);
      expect(g1.containsChild(b), false);
      expect(g2.containsChild(b), isTrue);
      expect(identical(b.parent, g2), isTrue);

      // 动态修改 zIndex 后 _children 顺序实时更新
      a.zIndex = 10;
      expect(g1.children.toList(), [c, a]);

      g1.dispose();
      g2.dispose();
    });

    test('中间容器不追踪脏区时，仍将局部脏区变换后传递给追踪脏区的祖先，且 memoryPressure 递归传播', () {
      final grandParent = _DirtyTrackingGroup(_FakeContext());
      final mid = ViewGroupNode(_FakeContext());
      final leaf = _MemoryTrackNode(_FakeContext());
      grandParent.addViewInner(mid, relayout: false);
      mid.addViewInner(leaf, relayout: false);

      grandParent.measure(LayoutReason.firstLayout, const MeasureSpec.exactly(200), const MeasureSpec.exactly(200));
      grandParent.layout(LayoutReason.firstLayout, 0, 0, 200, 200);
      mid.layout(LayoutReason.firstLayout, 10, 20, 110, 120);
      leaf.layout(LayoutReason.firstLayout, 5, 6, 45, 46);

      leaf.repaint(dirty: [const Rect.fromLTWH(1, 2, 10, 10)]);
      final recorder = PictureRecorder();
      grandParent.draw(Canvas2.from(() {}, Canvas(recorder)));
      recorder.endRecording().dispose();

      expect(grandParent.consumed?.isFull, false);
      // (1, 2) + leaf(5, 6) + mid(10, 20) = (16, 28)
      expect(grandParent.consumed?.dirtyList, [const Rect.fromLTWH(16, 28, 10, 10)]);

      grandParent.memoryPressure();
      expect(leaf.memoryPressureCount, 1);

      grandParent.dispose();
    });
  });

  group('Canvas2 & LayerBuilder', () {
    test('Canvas2.drawRSuperellipse 正确计数，LayerBuilder 正确叠加 offset 并使用 outerRect 与防 NaN', () {
      final counter = CanvasCounter();
      final recorder = PictureRecorder();
      final c2 = Canvas2.from(() {}, Canvas(recorder), counter: counter);
      c2.drawRSuperellipse(
        RSuperellipse.fromRectAndRadius(const Rect.fromLTWH(0, 0, 20, 20), const Radius.circular(6)),
        Paint(),
      );
      expect(counter.drawRSuperellipseCount, 1);
      recorder.endRecording().dispose();

      final builder = LayerBuilder();
      builder.setOpacity(double.nan); // 不应抛异常
      builder.setOffset(const Offset(10, 20));
      builder.setClip(clip: RRectClipper(RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 20, 20), const Radius.circular(10))));

      final container = ContainerLayer();
      final ctx = _TestPaintingContext(container, const Rect.fromLTWH(0, 0, 200, 200));
      var painted = false;
      builder.applyLayer(ctx, const Offset(5, 7), (childCtx, off) {
        painted = true;
      });
      ctx.finish();
      expect(painted, isTrue);

      final offsetLayer = container.firstChild as OffsetLayer;
      expect(offsetLayer.offset, const Offset(15, 27));
      final clipLayer = offsetLayer.firstChild as ClipRRectLayer;
      expect(clipLayer.clipRRect, RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 20, 20), const Radius.circular(10)));

      builder.dispose();
      container.dispose();
    });
  });

  group('RenderAdapter 生命周期、无界约束与 DPR 更新', () {
    testWidgets('无界约束返回有限尺寸、DPR 变更复用 Context、bridge 变更正确解绑旧 FocusNode 并绑定新 FocusNode', (tester) async {
      final option = ChartOption(marks: const []);
      final controller1 = ChartController();
      final controller2 = ChartController();
      addTearDown(controller1.dispose);
      addTearDown(controller2.dispose);

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(width: 240, height: 180, child: Chart(option, controller: controller1)),
        ),
      );
      await tester.pump();

      final ro = _findRenderAdapter(tester);
      expect(ro, isNotNull);
      // 无界约束下 computeDryLayout 返回有限尺寸（不产生 double.infinity）
      final unboundedDry = ro!.computeDryLayout(const BoxConstraints());
      expect(unboundedDry.isFinite, isTrue);
      expect(unboundedDry.width, greaterThan(0));
      expect(unboundedDry.height, greaterThan(0));
      final minUnboundedDry = ro.computeDryLayout(const BoxConstraints(minWidth: 420, minHeight: 360));
      expect(minUnboundedDry, const Size(420, 360));

      final firstContext = controller1.context;
      expect(firstContext, isNotNull);

      // 仅改变 devicePixelRatio 时，应复用同一 Context 实例并轻量更新 DPR
      final provider = ro.getTickerProvider();
      ro.onUpdateRender(provider, option, controller1, ro.bridge, 3.0);
      expect(identical(controller1.context, firstContext), isTrue);
      expect(firstContext!.devicePixelRatio, 3.0);

      // 切换 bridge 时，旧 bridge.keyFocusNode.onKeyEvent 应解绑，新 bridge.keyFocusNode.onKeyEvent 应绑定
      final oldBridge = ro.bridge;
      expect(oldBridge.keyFocusNode.onKeyEvent, isNotNull);
      final newFocus = FocusNode();
      addTearDown(newFocus.dispose);
      final newObs = ValueObs<ChartLayoutData>(
        ChartLayoutData(chartSize: Size.zero, canvasSize: Size.zero, canvasOffset: Offset.zero),
      );
      addTearDown(newObs.dispose);
      final newBridge = ComponentBridge(
        rootKey: GlobalKey(),
        viewLayoutObs: newObs,
        keyFocusNode: newFocus,
        cursorStyleObs: ValueObs(SystemMouseCursors.basic),
      );

      ro.onUpdateRender(provider, option, controller2, newBridge, 2.0);
      expect(oldBridge.keyFocusNode.onKeyEvent, isNull);
      expect(newBridge.keyFocusNode.onKeyEvent, isNotNull);

      // 派发 LifecycleType.dispose 时视图树仍可访问（尚未提前销毁）
      bool? rootDisposedDuringEvent;
      final activeCtx = controller2.context;
      activeCtx?.listenerEvent<LifecycleEvent>((e) {
        if (e.type == LifecycleType.dispose) {
          rootDisposedDuringEvent = activeCtx.viewManager.rootView?.isNodeDisposed;
        }
      });

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(rootDisposedDuringEvent, isNot(true));
    });

    testWidgets('RenderAdapter.requestLayout 保留 isForce 并在 afterLayout 期间仍能调度下一帧重排', (tester) async {
      final option = ChartOption(marks: const []);
      final controller = ChartController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(width: 200, height: 150, child: Chart(option, controller: controller)),
        ),
      );
      await tester.pump();

      final ro = _findRenderAdapter(tester)!;
      final ctx = controller.context!;
      var afterLayoutCount = 0;
      var triggeredOnce = false;
      ctx.listenerEvent<LifecycleEvent>((e) {
        if (e.type == LifecycleType.afterLayout) {
          afterLayoutCount++;
          if (!triggeredOnce) {
            triggeredOnce = true;
            // 在 _inLayout == true 的 afterLayout 阶段请求布局，不应被静默吞掉
            ro.requestLayout(LayoutReason.dataChange);
            // 同帧后续低优先级请求不应覆盖 dataChange 的 isForce
            ro.requestLayout(LayoutReason.other);
          }
        }
      });

      ro.requestLayout(LayoutReason.forceLayout);
      await tester.pump();
      await tester.pump();

      expect(afterLayoutCount, greaterThanOrEqualTo(2));
    });
  });
}

RenderAdapter? _findRenderAdapter(WidgetTester tester) {
  RenderAdapter? found;
  void visit(RenderObject object) {
    if (object is RenderAdapter) {
      found = object;
      return;
    }
    object.visitChildren(visit);
  }

  for (final view in tester.binding.renderViews) {
    visit(view);
  }
  return found;
}

class _FakeContext extends Fake implements Context {}

class _RecordingParent implements ViewParent {
  final List<LayoutReason> layoutRequests = [];
  int repaintCount = 0;

  @override
  ViewParent? getParent() => null;

  @override
  void requestLayout(LayoutReason reason) => layoutRequests.add(reason);

  @override
  void repaintChild(RenderNode child, List<Rect>? childDirtyList) => repaintCount++;
}

class _BoundsTrackNode extends ViewNode {
  Offset? seenGlobalOffsetOnBoundsChange;

  _BoundsTrackNode(super.context);

  void initBounds(Offset offset, Size size) => setBounds(offset, size);

  @override
  void onBoundsChange(Rect old, Rect newBounds) {
    seenGlobalOffsetOnBoundsChange = globalOffset;
  }
}

class _BoundsTrackGroup extends ViewGroupNode {
  Offset? seenGlobalOffsetOnBoundsChange;

  _BoundsTrackGroup(super.context);

  void setLayoutParams(LayoutParams lp) => layoutParams = lp;

  @override
  void onBoundsChange(Rect old, Rect newBounds) {
    seenGlobalOffsetOnBoundsChange = globalOffset;
  }
}

class _TestPaintingContext extends PaintingContext {
  _TestPaintingContext(super.containerLayer, super.estimatedBounds);

  void finish() => stopRecordingIfNeeded();
}

class _ThrowingDrawNode extends ViewNode {
  bool shouldThrow = false;
  int drawCalls = 0;

  _ThrowingDrawNode(super.context);

  void initBounds(Offset offset, Size size) => setBounds(offset, size);

  @override
  void onDraw(Canvas2 canvas) {
    drawCalls++;
    if (shouldThrow) {
      throw StateError('draw boom');
    }
  }
}

class _DirtyTrackingGroup extends ViewGroupNode {
  DirtyArea? consumed;

  _DirtyTrackingGroup(super.context);

  @override
  bool get tracksChildDirtyRegions => true;

  @override
  void onConsumeDirtyArea(DirtyArea dirtyArea) {
    consumed = dirtyArea;
  }
}

class _MemoryTrackNode extends ViewNode {
  int memoryPressureCount = 0;

  _MemoryTrackNode(super.context);

  @override
  void onMemoryPressure() {
    memoryPressureCount++;
  }
}
