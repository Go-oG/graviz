import 'dart:ui';

import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart' hide EventDispatcher;
import 'package:graviz/graviz.dart' hide Align, isTrue;
import 'package:graviz/graviz.dart' as gz show Align;

class _TestContext extends Fake implements Context {
  @override
  final ActionDispatcher actionDispatcher = ActionDispatcher();

  @override
  final EventDispatcher eventDispatcher = EventDispatcher();

  @override
  void dispatchEvent(ChartEvent event) => eventDispatcher.dispatch(event);

  @override
  void dispose() {
    actionDispatcher.dispose();
    eventDispatcher.dispose();
  }
}

class _FakeCoordView extends ViewGroupNode implements CoordView {
  _FakeCoordView(super.context);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSliderDataSource implements SliderDataSource {
  @override
  final Coord controlCoord = Cartesian();
  SliderState state;

  _FakeSliderDataSource(this.state);

  @override
  SliderState sliderStateOf(AxisDim direction) => state;
}

class _TestIndicator extends BaseIndicatorShape {
  @override
  IndicatorResolvedValue? resolve(Offset localOffset) => null;

  @override
  void drawResolved(Canvas2 canvas, IndicatorResolvedValue resolved) {}
}

void main() {
  group('Axis & Indicator 修复验证', () {
    test('AxisLabelShape rotate 透传到 labelStyle，CurveAxisShape 支持 dash', () {
      const info = AxisLabelInfo(
        scaleData: ScaleData(index: 0, allIndex: 1, pos: Normalized(0.5), value: 'A'),
        value: 'A',
        label: 'Hello',
      );
      final shape = AxisLabelShape(info, rotate: const Angle.degrees(45));
      expect(shape.labelStyle.rotate, const Angle.degrees(45));
      shape.dispose();

      final counter = CanvasCounter();
      final recorder = PictureRecorder();
      final canvas = Canvas2.from(() {}, Canvas(recorder), counter: counter);
      final curve = CurveAxisShape(
        center: const Offset(50, 50),
        radius: 30,
        startAngle: Angle.zero,
        sweepAngle: const Angle.degrees(180),
        value: info.scaleData,
        dash: const [4, 4],
      );
      curve.draw(canvas, null, const PaintStyle.stroke(strokeColor: Color(0xFF000000), strokeWidth: 1));
      recorder.endRecording().dispose();
      expect(counter.drawPathCount, greaterThan(0));
      curve.dispose();
    });

    test('BaseIndicatorShape clampAngleToSweep 零跨度返回 start，applyDirectionalAlign 支持垂直方向', () {
      final indicator = _TestIndicator();
      addTearDown(indicator.dispose);
      expect(indicator.clampAngleToSweep(2.5, 1.0, 0.0), closeTo(1.0, 1e-6));
      final vertical = indicator.applyDirectionalAlign(
        anchor: const Offset(10, 10),
        direction: const Offset(0, -1),
        distance: 8,
        align: IndicatorLabelAlign.auto,
      );
      expect(vertical.dx, closeTo(10, 1e-6));
      expect(vertical.dy, closeTo(2, 1e-6));
    });
  });

  group('Slider & Scrollbar 修复验证', () {
    test('SliderView 手柄拖拽不退化为 start==end、不反向跳变、缩放后 moveRange 保持 span', () {
      final ctx = _TestContext();
      addTearDown(ctx.dispose);

      final ds = _FakeSliderDataSource(
        SliderState(
          range: NormalizedRange.of(0.05, 0.10),
          scroll: 0,
          contentLength: 400,
          scrollEnabled: true,
          zoomEnabled: true,
        ),
      );
      final slider = SliderView(
        ctx,
        const SliderSpec.x(minRangeRatio: 0.2, selectionDraggable: false),
        dataSource: ds,
      );
      slider.measure(LayoutReason.firstLayout, const MeasureSpec.exactly(200), const MeasureSpec.exactly(20));
      slider.layout(LayoutReason.firstLayout, 0, 0, 200, 20);

      // 缩放后 span(0.05) < minRangeRatio(0.2)，向右拖 startHandle 不应向左跳到 0
      final nextStart = slider.rangeForDrag(SliderPart.startHandle, NormalizedRange.of(0.05, 0.10), 0.01);
      expect(nextStart, isNotNull);
      expect(nextStart!.start.value, greaterThanOrEqualTo(0.05));
      expect(nextStart.end.value, greaterThan(nextStart.start.value));

      // moveRange 平移保持原 span，不被 minRangeRatio 强行放大
      final moved = slider.moveRange(NormalizedRange.of(0.0, 0.25), 0.75);
      expect(moved, isNotNull);
      expect(moved!.start.value, closeTo(0.75, 1e-6));
      expect(moved.end.value, closeTo(1.0, 1e-6));

      // selectionDraggable == false 时 canUpdateDrag 必须为 false
      expect(slider.canUpdateDrag(SliderPart.selection), isFalse);

      // normalizeRange 拒绝 NaN
      expect(slider.normalizeRange(double.nan, 0.5), isNull);

      // hitRect 空矩形返回 Rect.zero，且独立膨胀横纵轴
      expect(slider.hitRect(Rect.zero), Rect.zero);
      final inflated = slider.hitRect(const Rect.fromLTWH(10, 8, 100, 4));
      expect(inflated.left, 10);
      expect(inflated.right, 110);
      expect(inflated.height, greaterThanOrEqualTo(slider.minHitSize));

      // minRangeRatio == 0 时拖动到重合不产生 start == end
      final zeroMinSlider = SliderView(ctx, const SliderSpec.x(minRangeRatio: 0), dataSource: ds);
      final dragged = zeroMinSlider.rangeForDrag(SliderPart.startHandle, NormalizedRange.of(0.2, 0.5), 0.5);
      expect(dragged, isNotNull);
      expect(dragged!.start.value, lessThan(dragged.end.value));

      // Scrollbar 对无穷 contentLength 安全返回 null
      final scrollAction = const DefaultScrollbarActionBuilder().build(
        SliderActionContext(
          spec: SliderSpec.scrollbar(direction: AxisDim.x),
          coord: ds.controlCoord,
          visualDirection: AxisDim.x,
          state: const SliderState(
            range: NormalizedRange.full,
            scroll: 0,
            contentLength: double.infinity,
            scrollEnabled: true,
            zoomEnabled: true,
          ),
          phase: SliderActionPhase.update,
          part: SliderPart.selection,
          targetRange: NormalizedRange.of(0.0, 0.5),
          localPosition: Offset.zero,
        ),
      );
      expect(scrollAction, isNull);

      slider.dispose();
      zeroMinSlider.dispose();
    });
  });

  group('BrushView / Tooltip / Title 修复验证', () {
    test('BrushView 无效选区正确清除、只派发一次 end 事件且未布局前不崩溃', () {
      final ctx = _TestContext();
      addTearDown(ctx.dispose);

      final parent = _FakeCoordView(ctx);
      final brushView = BrushView(ctx);
      parent.addViewInner(brushView, relayout: false);

      final events = <BrushEvent>[];
      final sub = ctx.eventDispatcher.listener<BrushEvent>(events.add);
      addTearDown(sub.dispose);

      const brush = Brush(minSelectionSize: 20);
      // 未布局前收到 BrushAction 不崩溃
      brushView.handleAction(
        ctx,
        BrushAction(op: BrushOp.start, brush: brush, globalRect: const Rect.fromLTWH(0, 0, 50, 50), coord: parent),
      );
      expect(brushView.selection, isNull);

      parent.measure(LayoutReason.firstLayout, const MeasureSpec.exactly(200), const MeasureSpec.exactly(200));
      parent.layout(LayoutReason.firstLayout, 0, 0, 200, 200);
      brushView.measure(LayoutReason.firstLayout, const MeasureSpec.exactly(200), const MeasureSpec.exactly(200));
      brushView.layout(LayoutReason.firstLayout, 0, 0, 200, 200);

      // 有效选区只派发一次 BrushOp.end
      brushView.handleAction(
        ctx,
        BrushAction(op: BrushOp.start, brush: brush, globalRect: const Rect.fromLTWH(10, 10, 50, 50), coord: parent),
      );
      events.clear();
      brushView.handleAction(
        ctx,
        BrushAction(op: BrushOp.end, brush: brush, globalRect: const Rect.fromLTWH(10, 10, 50, 50), coord: parent),
      );
      expect(events.where((e) => e.op == BrushOp.end), hasLength(1));
      expect(brushView.selection, isNotNull);

      // 无效（过小）选区结束时必须清空 selection
      brushView.handleAction(
        ctx,
        BrushAction(op: BrushOp.end, brush: brush, globalRect: const Rect.fromLTWH(10, 10, 5, 5), coord: parent),
      );
      expect(brushView.selection, isNull);

      parent.dispose();
    });

    test('TooltipAnchor 防护 NaN 与无限 minWidth', () {
      final option = ChartOption(marks: const [], coord: [Cartesian()]);
      const tooltip = Tooltip(minWidth: double.infinity, maxWidth: 200, confine: true);
      final menu = TooltipMenu(option, tooltip, const Offset(double.nan, double.nan), const []);

      final constraints = TooltipAnchor.resolveChildConstraints(
        menu: menu,
        constraints: const fw.BoxConstraints(maxWidth: 400, maxHeight: 300),
      );
      expect(constraints.minWidth.isFinite, isTrue);
      expect(constraints.minWidth, lessThanOrEqualTo(constraints.maxWidth));

      final pos = TooltipAnchor.resolvePosition(
        menu: menu,
        anchorOffset: Offset.zero,
        parentSize: const Size(400, 300),
        childSize: const Size(100, 50),
      );
      expect(pos.dx.isFinite, isTrue);
      expect(pos.dy.isFinite, isTrue);
    });

    testWidgets('ChildTitleView 空文本返回 SizedBox.shrink 且应用 padding 与 gap', (tester) async {
      final emptyOption = ChartOption(
        marks: const [],
        coord: [Cartesian()],
        title: const ChartTitle(show: true, text: '', subText: ''),
      );
      await tester.pumpWidget(
        fw.Directionality(textDirection: fw.TextDirection.ltr, child: ChildTitleView(emptyOption)),
      );
      expect(find.byType(fw.Container), findsNothing);

      final option = ChartOption(
        marks: const [],
        coord: [Cartesian()],
        title: const ChartTitle(
          show: true,
          text: 'Main',
          subText: 'Sub',
          gap: 12,
          padding: fw.EdgeInsets.all(10),
          textAlign: gz.Align.end,
        ),
      );
      await tester.pumpWidget(
        fw.Directionality(textDirection: fw.TextDirection.ltr, child: ChildTitleView(option)),
      );
      expect(find.text('Main'), findsOneWidget);
      expect(find.text('Sub'), findsOneWidget);
      final mainRect = tester.getRect(find.text('Main'));
      final subRect = tester.getRect(find.text('Sub'));
      expect(subRect.top - mainRect.bottom, closeTo(12, 1e-6));
    });
  });
}
