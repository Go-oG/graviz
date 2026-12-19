import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide isTrue;

void main() {
  group('ElementByInteraction & ElementHoverScale 修复验证', () {
    testWidgets('ElementHighlightByX 联动高亮同 X 所有非重叠元素并置灰其余元素', (tester) async {
      final mark = _buildMultiPointMark();
      final interaction = ElementHighlightByX(debounceWait: Duration.zero);
      final controller = ChartController();
      await _pumpChart(
        tester,
        controller,
        ChartOption(coord: [Cartesian()], marks: [mark], interactions: [interaction]),
      );

      final context = controller.context!;
      final markView = context.viewManager.markViewMap[mark]!;
      final elements = markView.getAllElements().whereType<LeafElement>().toList();
      expect(elements, hasLength(4));

      // 系列 A 的最小值落在绘图区下边缘，同 X 的 B 点也应高亮。
      final targetA = elements.firstWhere((e) => (e.datum.origin! as Map)['x'] == 1 && (e.datum.origin! as Map)['series'] == 'A');
      final targetB = elements.firstWhere((e) => (e.datum.origin! as Map)['x'] == 1 && (e.datum.origin! as Map)['series'] == 'B');
      final otherA = elements.firstWhere((e) => (e.datum.origin! as Map)['x'] == 2 && (e.datum.origin! as Map)['series'] == 'A');
      final otherB = elements.firstWhere((e) => (e.datum.origin! as Map)['x'] == 2 && (e.datum.origin! as Map)['series'] == 'B');

      final hitPos = markView.localToGlobal(targetA.boundary.boxCenter, includeScroll: true);
      interaction.onHoverUpdate(
        context,
        GestureEvent(type: GestureType.hoverMove, rawEvent: PointerHoverEvent(position: hitPos)),
      );

      expect(targetA.containsState(NodeState.active), isTrue);
      expect(targetB.containsState(NodeState.active), isTrue);
      expect(otherA.containsState(NodeState.inactive), isTrue);
      expect(otherB.containsState(NodeState.inactive), isTrue);

      // 禁用交互应立即清理所有活跃与置灰状态
      interaction.enable = false;
      expect(targetA.status, isEmpty);
      expect(targetB.status, isEmpty);
      expect(otherA.status, isEmpty);
      expect(otherB.status, isEmpty);

      await _disposeChart(tester, controller);
      expect(interaction.isDisposed, isFalse);
      interaction.dispose();
      expect(interaction.isDisposed, isTrue);
    });

    testWidgets('ElementSelect multiSelect 支持增量多选、单个取消与全部清空', (tester) async {
      final mark = _buildMultiPointMark();
      final interaction = ElementSelect(multiSelect: true);
      final controller = ChartController();
      await _pumpChart(
        tester,
        controller,
        ChartOption(coord: [Cartesian()], marks: [mark], interactions: [interaction]),
      );

      final context = controller.context!;
      final markView = context.viewManager.markViewMap[mark]!;
      final elements = markView.getAllElements().whereType<LeafElement>().toList();
      final e0 = elements[0];
      final e1 = elements[1];
      final e2 = elements[2];

      void tapElement(LeafElement e) {
        final pos = markView.localToGlobal(e.boundary.boxCenter, includeScroll: true);
        interaction.onTap(context, GestureEvent(type: GestureType.tap, rawEvent: PointerUpEvent(position: pos)));
      }

      // 1) 选中 e0：e0 selected，其余 unselected
      tapElement(e0);
      expect(e0.containsState(NodeState.selected), isTrue);
      expect(e1.containsState(NodeState.unselected), isTrue);
      expect(e2.containsState(NodeState.unselected), isTrue);

      // 2) 追加选中 e1：e0/e1 selected，e2 保持 unselected
      tapElement(e1);
      expect(e0.containsState(NodeState.selected), isTrue);
      expect(e1.containsState(NodeState.selected), isTrue);
      expect(e2.containsState(NodeState.unselected), isTrue);

      // 3) 再次点击 e0 取消选中：e0 退回 unselected，e1 仍 selected，e2 保持 unselected
      tapElement(e0);
      expect(e0.containsState(NodeState.unselected), isTrue);
      expect(e1.containsState(NodeState.selected), isTrue);
      expect(e2.containsState(NodeState.unselected), isTrue);

      // 4) 取消最后一个选中项 e1：全员清空状态
      tapElement(e1);
      expect(e0.status, isEmpty);
      expect(e1.status, isEmpty);
      expect(e2.status, isEmpty);

      await _disposeChart(tester, controller);
    });

    testWidgets('ElementHoverScale 实际缩放 Shape 并在移出时还原', (tester) async {
      final mark = _buildMultiPointMark();
      final interaction = ElementHoverScale(hoverScaleRatio: 1.5);
      final controller = ChartController();
      await _pumpChart(
        tester,
        controller,
        ChartOption(coord: [Cartesian()], marks: [mark], interactions: [interaction]),
      );

      final context = controller.context!;
      final markView = context.viewManager.markViewMap[mark]!;
      final e0 = markView.getAllElements().whereType<LeafElement>().first;
      final pos = markView.localToGlobal(e0.boundary.boxCenter, includeScroll: true);

      interaction.onHoverStart(
        context,
        GestureEvent(type: GestureType.hoverStart, rawEvent: PointerEnterEvent(position: pos)),
      );
      expect(e0.shape.scaleX, closeTo(1.5, 1e-6));
      expect(e0.shape.scaleY, closeTo(1.5, 1e-6));

      interaction.onHoverEnd(
        context,
        GestureEvent(type: GestureType.hoverEnd, rawEvent: const PointerExitEvent()),
      );
      expect(e0.shape.scaleX, closeTo(1.0, 1e-6));
      expect(e0.shape.scaleY, closeTo(1.0, 1e-6));
      expect(e0.status, isEmpty);

      await _disposeChart(tester, controller);
    });
  });

  group('LegendFilter & LegendHighlight 修复验证', () {
    testWidgets('LegendHighlight 移出图例后恢复元素默认态而非全图置灰，且 setHover(null) 可清空', (tester) async {
      final mark = _buildMultiPointMark();
      final interaction = LegendHighlight(trigger: LegendHighlightTrigger.hover);
      final controller = ChartController();
      await _pumpChart(
        tester,
        controller,
        ChartOption(coord: [Cartesian()], marks: [mark], interactions: [interaction]),
      );

      final context = controller.context!;
      final markView = context.viewManager.markViewMap[mark]!;
      final elements = markView.getAllElements().whereType<LeafElement>().toList();
      final legends = context.legendManager.legends.toList();
      final itemA = legends.firstWhere((e) => e.seriesKey.value == 'A');

      // 悬停系列 A：A active，B inactive
      context.dispatchEvent(LegendHoverEvent(item: itemA, legends: legends, enter: true));
      for (final e in elements) {
        final isA = (e.datum.origin! as Map)['series'] == 'A';
        expect(e.containsState(isA ? NodeState.active : NodeState.inactive), isTrue);
      }

      // 移出系列 A：全部元素应彻底清空 active/inactive
      context.dispatchEvent(LegendHoverEvent(item: itemA, legends: legends, enter: false));
      for (final e in elements) {
        expect(e.status, isEmpty);
      }

      // setHover + setHover(null)
      interaction.setHover(itemA.displayName);
      expect(interaction.hasHighlight, isTrue);
      interaction.setHover(null);
      expect(interaction.hasHighlight, isFalse);
      for (final e in elements) {
        expect(e.status, isEmpty);
      }

      await _disposeChart(tester, controller);
    });

    testWidgets('LegendFilter single 模式初始全选状态下点击项正确切换为单选且支持 enable 开关', (tester) async {
      final mark = _buildMultiPointMark();
      final interaction = LegendFilter(mode: LegendFilterMode.single, allowEmptySelection: false);
      final controller = ChartController();
      await _pumpChart(
        tester,
        controller,
        ChartOption(coord: [Cartesian()], marks: [mark], interactions: [interaction]),
      );

      final context = controller.context!;
      final legends = context.legendManager.legends.toList();
      final itemA = legends.firstWhere((e) => e.seriesKey.value == 'A');
      final itemB = legends.firstWhere((e) => e.seriesKey.value == 'B');

      // 初始全部启用，点击 A 应切换为仅选中 A
      context.dispatchEvent(LegendItemClickEvent(item: itemA, legends: legends));
      expect(itemA.disabled, isFalse);
      expect(itemB.disabled, isTrue);
      expect(
        context.dataManager.markDatums(mark).map((d) => (d.origin! as Map)['series']).toSet(),
        {'A'},
      );

      // 禁用交互后点击 B 应被忽略
      interaction.enable = false;
      context.dispatchEvent(LegendItemClickEvent(item: itemB, legends: legends));
      expect(itemA.disabled, isFalse);
      expect(itemB.disabled, isTrue);

      await _disposeChart(tester, controller);
    });
  });

  group('Brush 几何、映射与轴刷选修复验证', () {
    test('BrushUtil 越界点不生成负宽矩形且 clampRectToExtent 限制超大选区', () {
      const extent = Rect.fromLTRB(20, 20, 120, 120);
      final normalized = BrushUtil.normalizeBrushRect(const Offset(5, 5), const Offset(10, 12), extent);
      expect(normalized.width, greaterThanOrEqualTo(0));
      expect(normalized.height, greaterThanOrEqualTo(0));
      expect(normalized.left, 20);
      expect(normalized.top, 20);

      final clamped = BrushUtil.clampRectToExtent(const Rect.fromLTRB(0, 0, 200, 180), extent);
      expect(clamped, extent);
    });

    test('BrushHitTester 尊重 enabledHandles 且无角落死区，BrushController 跨对边翻转保持锚点', () {
      const extent = Rect.fromLTWH(0, 0, 200, 100);
      const testerNoMove = BrushHitTester(
        handleSize: 24,
        enabledHandles: {BrushHitPart.left, BrushHitPart.right},
      );
      const rect = Rect.fromLTWH(50, 0, 60, 100);
      // 禁用 selection 后选区内部返回 background
      expect(testerNoMove.hitTest(rect, const Offset(80, 50)).part, BrushHitPart.background);
      // X 模式下左边界顶部角落无 12px 死区
      expect(testerNoMove.hitTest(rect, const Offset(50, 2)).part, BrushHitPart.left);

      // 拖左控制柄越过右边界翻转后不塌缩
      final ctrl = BrushController(
        extent: extent,
        mode: BrushMode.x,
        hitTester: testerNoMove,
        stateCallback: (_) {},
      );
      ctrl.move(50, 0, 100, 100);
      ctrl.start(const Offset(50, 50), part: BrushHitPart.left);
      final flipped1 = ctrl.update(const Offset(140, 50))!;
      expect(flipped1.left, closeTo(100, 1e-6));
      expect(flipped1.right, closeTo(140, 1e-6));
      final flipped2 = ctrl.update(const Offset(160, 50))!;
      expect(flipped2.left, closeTo(100, 1e-6));
      expect(flipped2.right, closeTo(160, 1e-6));
      ctrl.dispose();
    });

    testWidgets('BrushSelectionMapper 正确处理连续 Y 轴反转与视口滚动', (tester) async {
      final coord = Cartesian();
      final mark = _buildMultiPointMark();
      final brushFilter = BrushFilterInteraction(
        brush: const Brush(mode: BrushMode.y, strategy: BrushHitStrategy.center),
      );
      final controller = ChartController();
      await _pumpChart(
        tester,
        controller,
        ChartOption(coord: [coord], marks: [mark], interactions: [brushFilter]),
      );

      final context = controller.context!;
      final coordView = context.viewManager.coordViewOf(coord)!;
      final plotGlobal = coordView.windowBox.shift(coordView.globalOffset);

      // 框选图表上半区（视觉 top 附近），连续 Y 轴应过滤保留高 Y 数据（y=30 / y=40），而非底部 y=10
      final topHalf = Rect.fromLTRB(plotGlobal.left, plotGlobal.top, plotGlobal.right, plotGlobal.center.dy);
      brushFilter.moveToSelection(context, coord, topHalf);
      final filteredYs = context.dataManager.markDatums(mark).map((d) => (d.origin! as Map)['y'] as num).toList();
      expect(filteredYs, isNotEmpty);
      expect(filteredYs.every((y) => y >= 25), isTrue);

      // 缩放滚动后 pixelsOf 与 selectionOf 保持互逆
      coordView.xViewPort.setMaxZoom(4);
      coordView.xViewPort.zoomAtView(2.0);
      coordView.xViewPort.scrollByView(30);
      const mapper = BrushSelectionMapper();
      final sel = DomainRangeSelection(
        domainX: NormalizedRange.of(0.3, 0.6),
        domainY: NormalizedRange.of(0.2, 0.8),
      );
      final pixels = mapper.pixelsOf(context, coordView, sel);
      final roundTrip = mapper.selectionOf(context, coordView, pixels);
      expect(roundTrip.domainX.start.value, closeTo(0.3, 1e-5));
      expect(roundTrip.domainX.end.value, closeTo(0.6, 1e-5));
      expect(roundTrip.domainY.start.value, closeTo(0.2, 1e-5));
      expect(roundTrip.domainY.end.value, closeTo(0.8, 1e-5));

      await _disposeChart(tester, controller);
    });

    testWidgets('BrushAxisHighlightInteraction 在坐标轴区域起手拖拽能正常高亮元素', (tester) async {
      final coord = Cartesian();
      final mark = _buildMultiPointMark();
      final axisBrush = BrushAxisHighlightInteraction(brush: const Brush(mode: BrushMode.x));
      final controller = ChartController();
      await _pumpChart(
        tester,
        controller,
        ChartOption(coord: [coord], marks: [mark], interactions: [axisBrush]),
      );

      final context = controller.context!;
      final coordView = context.viewManager.coordViewOf(coord)!;
      final xAxis = coordView.axisViewList.firstWhere((a) => a.axisDim == AxisDim.x);
      final axisBox = xAxis.globalBox;

      final startPos = Offset(axisBox.left, axisBox.center.dy);
      final endPos = Offset(axisBox.center.dx, axisBox.center.dy);
      expect(axisBrush.hitTest(context, startPos), isTrue);

      axisBrush.onScrollStart(
        context,
        GestureEvent(type: GestureType.scrollStart, rawEvent: PointerDownEvent(position: startPos)),
      );
      axisBrush.onScrollUpdate(
        context,
        GestureEvent(type: GestureType.scrollMove, rawEvent: PointerMoveEvent(position: endPos)),
      );
      axisBrush.onScrollEnd(
        context,
        GestureEvent(type: GestureType.scrollEnd, rawEvent: PointerUpEvent(position: endPos)),
      );

      final markView = context.viewManager.markViewMap[mark]!;
      final elements = markView.getAllElements().whereType<LeafElement>().toList();
      final hasActive = elements.any((e) => e.containsState(NodeState.active));
      final hasInactive = elements.any((e) => e.containsState(NodeState.inactive));
      expect(hasActive, isTrue);
      expect(hasInactive, isTrue);

      await _disposeChart(tester, controller);
    });
  });

  group('CoordZoom / SliderWheel / Indicator / Fisheye / Tooltip 修复验证', () {
    testWidgets('CoordZoomInteraction 默认 allowLessOne=false 允许从高倍缩小回 1x', (tester) async {
      final coord = Cartesian();
      final zoom = CoordZoomInteraction(enableX: true, enableY: false);
      final controller = ChartController();
      await _pumpChart(
        tester,
        controller,
        ChartOption(coord: [coord], marks: const [], interactions: [zoom]),
      );

      final context = controller.context!;
      final coordView = context.viewManager.coordViewOf(coord)!;
      coordView.xViewPort.setMaxZoom(8);
      final center = coordView.windowBox.shift(coordView.globalOffset).center;

      // 先放大到 4x
      zoom.onZoomStart(
        context,
        GestureEvent(type: GestureType.zoomStart, rawEvent: PointerDownEvent(position: center), focalPoint: center),
      );
      zoom.onZoomUpdate(
        context,
        GestureEvent(
          type: GestureType.zoomUpdate,
          rawEvent: PointerMoveEvent(position: center),
          focalPoint: center,
          scale: 4.0,
        ),
      );
      zoom.onZoomEnd(context);
      expect(coordView.xViewPort.zoom, closeTo(4.0, 1e-6));

      // 再缩小一半回 2x（此前因 delta < 1 被 allowLessOne=false 拦截导致完全无法缩小）
      zoom.onZoomStart(
        context,
        GestureEvent(type: GestureType.zoomStart, rawEvent: PointerDownEvent(position: center), focalPoint: center),
      );
      zoom.onZoomUpdate(
        context,
        GestureEvent(
          type: GestureType.zoomUpdate,
          rawEvent: PointerMoveEvent(position: center),
          focalPoint: center,
          scale: 0.5,
        ),
      );
      zoom.onZoomEnd(context);
      expect(coordView.xViewPort.zoom, closeTo(2.0, 1e-6));

      await _disposeChart(tester, controller);
    });

    testWidgets('SliderWheel 缩放焦点按视口区间线性映射，且大滚轮步长不塌缩且对称可逆', (tester) async {
      final coord = Cartesian();
      final wheel = SliderWheel(x: SliderWheelDirection.always, y: SliderWheelDirection.never);
      final controller = ChartController();
      await _pumpChart(
        tester,
        controller,
        ChartOption(coord: [coord], marks: const [], interactions: [wheel]),
      );

      final context = controller.context!;
      final coordView = context.viewManager.coordViewOf(coord)!;
      coordView.xViewPort.setMaxZoom(20);
      // 预先缩放到 [0.4, 0.6]
      coordView.xViewPort.zoomToRange(NormalizedRange.of(0.4, 0.6));

      final plot = coordView.windowBox.shift(coordView.globalOffset);
      // 光标在图表左 1/4 处（屏幕归一化 0.25，对应数据中心 0.4 + 0.25*0.2 = 0.45）
      final cursorPos = Offset(plot.left + plot.width * 0.25, plot.center.dy);
      final beforeStart = coordView.xViewPort.dataRange.start.value;
      final beforeEnd = coordView.xViewPort.dataRange.end.value;

      // 极大负增量 -100 不应产生负倍率直接塌缩到 minRange
      wheel.onScrollUpdate(
        context,
        GestureEvent(
          type: GestureType.scrollMove,
          rawEvent: PointerScrollEvent(position: cursorPos, scrollDelta: const Offset(0, -100)),
          delta: const Offset(0, -100),
        ),
      );
      final midRange = coordView.xViewPort.dataRange;
      expect(midRange.end.value - midRange.start.value, greaterThan(0.05));
      // 数据点 0.45 在缩放前后应保持在 1/4 屏幕位置
      final ratioAtCursor = (0.45 - midRange.start.value) / (midRange.end.value - midRange.start.value);
      expect(ratioAtCursor, closeTo(0.25, 1e-4));

      // 下一帧等量反向滚轮 +100 应精确还原到 [0.4, 0.6]
      await tester.pump();
      wheel.onScrollUpdate(
        context,
        GestureEvent(
          type: GestureType.scrollMove,
          rawEvent: PointerScrollEvent(position: cursorPos, scrollDelta: const Offset(0, 100)),
          delta: const Offset(0, 100),
        ),
      );
      expect(coordView.xViewPort.dataRange.start.value, closeTo(beforeStart, 1e-4));
      expect(coordView.xViewPort.dataRange.end.value, closeTo(beforeEnd, 1e-4));

      await _disposeChart(tester, controller);
    });

    test('SliderFilter 默认 trailing=true 保留快速拖动后的最终范围', () {
      final filter = SliderFilter();
      expect(filter.trailing, isTrue);
    });

    testWidgets('IndicatorMixin 在缩放滚动后保留 scroll 偏移，且 overflow=clamp 越界时不隐藏', (tester) async {
      final coord = Cartesian();
      final mark = _buildMultiPointMark();
      final controller = ChartController();
      await _pumpChart(
        tester,
        controller,
        ChartOption(coord: [coord], marks: [mark], interactions: const []),
      );

      final context = controller.context!;
      final coordView = context.viewManager.coordViewOf(coord)!;
      coordView.xViewPort.setMaxZoom(4);
      coordView.xViewPort.zoomToRange(NormalizedRange.of(0.5, 1.0));

      final plot = coordView.windowBox.shift(coordView.globalOffset);
      // 视口左边缘对应数据归一化 0.5（若漏传 includeScroll 会错算成 0.0）
      // ignore: invalid_use_of_protected_member
      final normLeft = coordView.indicatorLocalToNormalized(Offset.zero);
      expect(normLeft, isNotNull);
      expect(normLeft!.dx.value, closeTo(0.5, 1e-5));

      // overflow: clamp 在越界坐标下仍显示在边界而非返回空
      const clampIndicator = Indicator(
        axisDim: AxisDim.x,
        overflow: IndicatorOverflow.clamp,
      );
      final handled = coordView.handleIndicatorAction(
        CoordIndicatorAction.show(
          coord: coord,
          config: const [clampIndicator],
          position: Offset(plot.left - 30, plot.center.dy),
        ),
      );
      expect(handled, isTrue);

      await _disposeChart(tester, controller);
    });

    testWidgets('FisheyeInteraction 移动焦点时触发坐标系重排以更新元素投影', (tester) async {
      final coord = Cartesian();
      final mark = _buildMultiPointMark();
      final fisheye = FisheyeInteraction();
      final controller = ChartController();
      await _pumpChart(
        tester,
        controller,
        ChartOption(coord: [coord], marks: [mark], interactions: [fisheye]),
      );

      final context = controller.context!;
      final coordView = context.viewManager.coordViewOf(coord)!;
      final beforeLayoutVersion = coordView.layoutVersion;
      final plot = coordView.windowBox.shift(coordView.globalOffset);

      fisheye.onHoverStart(
        context,
        GestureEvent(
          type: GestureType.hoverStart,
          rawEvent: PointerEnterEvent(position: Offset(plot.left + plot.width * 0.2, plot.center.dy)),
        ),
      );
      await tester.pump();
      expect(coordView.layoutVersion, greaterThan(beforeLayoutVersion));

      await _disposeChart(tester, controller);
    });

    for (final (name, tooltip, expected) in [
      ('默认只显示命中点', TooltipInteraction(), [40]),
      ('共享时按 X 值分组', TooltipInteraction(shared: true), [10, 40]),
      ('共享时优先使用自定义分组', TooltipInteraction(shared: true, groupKey: (_, _) => 'all'), [10, 40, 30, 15]),
    ]) {
      testWidgets('TooltipInteraction $name', (tester) async {
        final mark = _buildMultiPointMark();
        final controller = ChartController();
        await _pumpChart(
          tester,
          controller,
          ChartOption(coord: [Cartesian()], marks: [mark], interactions: [tooltip]),
        );
        final context = controller.context!;
        final view = context.viewManager.markViewMap[mark]!;
        final points = view.getAllElements().whereType<LeafElement>();
        final target = points.firstWhere((e) => e.datum.rowDimData(Dim.y) == 40);
        final position = view.localToGlobal(target.boundary.boxCenter, includeScroll: true);
        final events = <TooltipEvent>[];
        final sub = context.eventDispatcher.listener<TooltipEvent>(events.add);
        tooltip.onHoverUpdate(
          context,
          GestureEvent(type: GestureType.hoverMove, rawEvent: PointerHoverEvent(position: position)),
        );
        expect(events.single.items.map((item) => item.element.datum.rowDimData(Dim.y)), unorderedEquals(expected));
        sub.dispose();
        await _disposeChart(tester, controller);
      });
    }

    testWidgets('TooltipInteraction 极坐标 ±π 接缝处正确匹配最近扇区，且 clickLock/tooltipId/未初始化 dispose 均安全', (tester) async {
      // 未初始化直接 dispose 不应抛空指针异常
      expect(() => TooltipInteraction().dispose(), returnsNormally);

      final polar = Polar(startAngle: const Angle.degrees(0), sweepAngle: Angle.full);
      final mark = PointMark<Map<String, Object>>(
        encoders: [
          Encoder.of(dim: Dim.x, fieldName: 'angle', accessor: (row, _) => row['angle']),
          Encoder.of(dim: Dim.y, fieldName: 'r', accessor: (row, _) => row['r']),
        ],
        dataProvider: ConstDataProvider([
          {'angle': 0.0, 'r': 10}, // 0 rad (右侧)
          {'angle': 0.49, 'r': 10}, // ~ +3.08 rad (靠近 +π)
          {'angle': 0.51, 'r': 10}, // ~ -3.08 rad (靠近 -π)
          {'angle': 1.0, 'r': 10}, // 2π (确保定义域为 [0, 1])
        ]),
        animation: null,
      );
      final tooltip = TooltipInteraction(
        toolTip: const Tooltip(),
        shared: true,
        clickLock: true,
        wait: Duration.zero,
      );
      final controller = ChartController();
      await _pumpChart(
        tester,
        controller,
        ChartOption(coord: [polar], marks: [mark], interactions: [tooltip]),
      );

      final context = controller.context!;
      final polarView = context.viewManager.coordViewOf(polar)!;
      final plot = polarView.windowBox.shift(polarView.globalOffset);
      final center = plot.center;

      final events = <TooltipEvent>[];
      final sub = context.eventDispatcher.listener<TooltipEvent>(events.add);

      // 点击空白区域（坐标系外）不应触发 clickLock 锁死
      tooltip.onTap(
        context,
        GestureEvent(type: GestureType.tap, rawEvent: const PointerUpEvent(position: Offset(-50, -50))),
      );

      // 悬停在角度 -3.12 rad（位于 -π 侧，紧邻 angle=0.51），应选中 angle=0.51 而非对面 angle=0.0
      final probe = Offset(
        center.dx + math.cos(-3.12) * (plot.width * 0.25),
        center.dy + math.sin(-3.12) * (plot.height * 0.25),
      );
      tooltip.onHoverUpdate(
        context,
        GestureEvent(type: GestureType.hoverMove, rawEvent: PointerHoverEvent(position: probe)),
      );
      expect(events.where((e) => e.op == TooltipOp.show), isNotEmpty);
      final shown = events.last;
      expect(shown.tooltipId, 'tooltip');
      expect((shown.items.first.element.datum.origin! as Map)['angle'], 0.51);

      // 移出后 hide 事件 tooltipId 与 show 一致
      tooltip.onHoverEnd(
        context,
        GestureEvent(type: GestureType.hoverEnd, rawEvent: const PointerExitEvent()),
      );
      final hidden = events.last;
      expect(hidden.op, TooltipOp.hide);
      expect(hidden.tooltipId, 'tooltip');

      sub.dispose();
      await _disposeChart(tester, controller);
    });
  });
}

PointMark<Map<String, Object>> _buildMultiPointMark() {
  return PointMark<Map<String, Object>>(
    encoders: [
      Encoder.of(dim: Dim.x, fieldName: 'x', accessor: (row, _) => row['x']),
      Encoder.of(dim: Dim.y, fieldName: 'y', accessor: (row, _) => row['y']),
      Encoder.of(dim: Dim.style, fieldName: 'series', accessor: (row, _) => row['series']),
    ],
    dataProvider: ConstDataProvider([
      {'series': 'A', 'x': 1, 'y': 10},
      {'series': 'B', 'x': 1, 'y': 40},
      {'series': 'A', 'x': 2, 'y': 30},
      {'series': 'B', 'x': 2, 'y': 15},
    ]),
    animation: null,
  );
}

Future<void> _pumpChart(
  WidgetTester tester,
  ChartController controller,
  ChartOption option,
) async {
  await tester.pumpWidget(
    fw.Directionality(
      textDirection: fw.TextDirection.ltr,
      child: fw.SizedBox(width: 400, height: 300, child: Chart(option, controller: controller)),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _disposeChart(WidgetTester tester, ChartController controller) async {
  await tester.pumpWidget(const fw.SizedBox.shrink());
  controller.dispose();
}
