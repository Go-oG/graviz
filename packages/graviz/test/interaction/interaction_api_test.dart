import 'dart:ui' show Color, Rect;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide isTrue;

const _scale = ScaleSpec(domains: [0, 100], nice: false, start0: false);

PointMark<int> _points({Coord? coord, num factor = 1, String? scaleId}) => PointMark<int>(
  coordId: coord?.id,
  dataProvider: ConstDataProvider([10, 20, 75, 90]),
  encoders: [
    Encoder.of(dim: Dim.x, fieldName: 'x', accessor: (v, _) => v, scale: _scale),
    Encoder.of(
      dim: Dim.y,
      fieldName: 'y',
      accessor: (v, _) => v * factor,
      scale: _scale,
      scaleId: scaleId,
      independent: scaleId != null,
    ),
    Encoder.of(dim: Dim.style, fieldName: 'series', accessor: (_, i) => i.isEven ? 'A' : 'B'),
  ],
);

Future<Context> _pump(
  WidgetTester tester,
  List<Mark> marks,
  List<Interaction> interactions, {
  List<Coord>? coords,
  Legend? legend,
}) async {
  final controller = ChartController();
  addTearDown(controller.dispose);
  final option = ChartOption(
    animation: AnimationSpec.none,
    marks: marks,
    legend: legend,
    coord: coords,
    composition: coords == null
        ? null
        : SpaceFlex(children: [for (final coord in coords) FlexItem(composition: CoordComposition(coord.id))]),
    interactions: interactions,
  );
  await tester.pumpWidget(
    fw.Directionality(
      textDirection: fw.TextDirection.ltr,
      child: Chart(option, controller: controller),
    ),
  );
  await tester.pumpAndSettle();
  return controller.context!;
}

Offset _at(MarkView view, int row) {
  final element = view.getAllElements().whereType<LeafElement>().firstWhere((e) => e.datum.rowData.index == row);
  return view.localToGlobal(element.boundary.boxCenter, includeScroll: true);
}

void main() {
  testWidgets('初始定位、过滤、标记和控制器共用提示框状态', (tester) async {
    final mark = _points();
    final other = _points();
    final events = <TooltipEvent>[];
    final tip = TooltipInteraction(
      marks: [mark],
      shared: true,
      activeMarker: true,
      disableAutoHide: true,
      initialTarget: TooltipTarget.where((d) => d.origin == 75),
      onChange: events.add,
      onHide: events.add,
    );
    final c = await _pump(tester, [mark, other], [tip]);
    final state = tester.state<TooltipWidgetState>(find.byType(TooltipWidget));
    final view = c.viewManager.markViewMap[mark]!;
    expect(events.single.items.single.element.datum.origin, 75);
    expect(state.tooltipObs.value!.markers.single.center, _at(view, 2));
    expect(c.controller.showTooltip(const TooltipTarget.index(1)), isTrue);
    expect(events.last.items.single.element.datum.origin, 20);
    expect(c.controller.showTooltip(TooltipTarget.position(_at(view, 0))), isTrue);
    expect(events.last.items.single.element.datum.origin, 10);
    c.controller.hideTooltip();
    c.controller.hideTooltip();
    expect(events.where((e) => e.op == TooltipOp.hide), hasLength(1));
    expect(state.tooltipObs.value, isNull);
    await tester.pumpAndSettle();
    expect(state.tooltipObs.value, isNull);
  });

  testWidgets('共享提示框在同一 X 上保留全部系列，十字线跟随距离指针最近的点', (tester) async {
    final high = _points();
    final low = _points(factor: .5);
    final events = <TooltipEvent>[];
    final tip = TooltipInteraction(shared: true, crosshair: Crosshair.all, onChange: events.add);
    final c = await _pump(tester, [high, low], [tip]);
    for (final mark in [high, low, high]) {
      final center = _at(c.viewManager.markViewMap[mark]!, 2);
      final pointer = center + const Offset(2, 4);
      expect(c.controller.showTooltip(TooltipTarget.position(pointer)), isTrue);
      expect(events.last.items.map((item) => item.mark), unorderedEquals([high, low]));
      expect(events.last.position, pointer);
      expect(events.last.anchorPosition, center);
    }
  });

  for (final transposed in [false, true]) {
    testWidgets('刷选以实际绘制点反算连续轴，转置=$transposed', (tester) async {
      final coord = Cartesian(transposed: transposed);
      final mark = _points(factor: transposed ? .5 : 1);
      final calls = <String>[];
      late BrushSelection result;
      final brush = BrushFilterInteraction(
        brush: const Brush(mode: BrushMode.y, strategy: BrushHitStrategy.center),
        onBrushStart: (_) => calls.add('start'),
        onBrushUpdate: (_) => calls.add('update'),
        onBrushEnd: (selection) {
          result = selection;
          calls.add('end');
        },
        onBrushRemove: () => calls.add('remove'),
      );
      final c = await _pump(tester, [mark], [brush], coords: [coord]);
      final view = c.viewManager.markViewMap[mark]!;
      final center = _at(view, 2);
      final rect = Rect.fromCircle(center: center, radius: 14);
      brush.onScrollStart(
        c,
        GestureEvent(
          type: GestureType.scrollStart,
          rawEvent: PointerDownEvent(position: rect.topLeft),
        ),
      );
      brush.onScrollUpdate(
        c,
        GestureEvent(
          type: GestureType.scrollMove,
          rawEvent: PointerMoveEvent(position: rect.bottomRight),
        ),
      );
      brush.onScrollEnd(
        c,
        GestureEvent(
          type: GestureType.scrollEnd,
          rawEvent: PointerUpEvent(position: rect.bottomRight),
        ),
      );
      expect(calls, ['start', 'update', 'end']);
      expect(result.datums.single.origin, 75);
      expect(result.elements.single.datum, result.datums.single);
      final bounds = result.rangeOf(mark, transposed ? AxisDim.x : AxisDim.y)!;
      expect(bounds.$1, lessThan(75));
      expect(bounds.$2, greaterThan(75));
      expect(c.dataManager.markDatums(mark).map((e) => e.origin), [75]);
      brush.removeBrush();
      expect(calls.last, 'remove');
      expect(c.dataManager.markDatums(mark), hasLength(4));
    });
  }

  testWidgets('选框右下角与散点重合时，刷选回调和筛选结果包含同一行', (tester) async {
    final mark = _points();
    late BrushSelection result;
    final brush = BrushFilterInteraction(
      brush: const Brush(mode: BrushMode.xy, strategy: BrushHitStrategy.center),
      onBrushEnd: (selection) => result = selection,
    );
    final c = await _pump(tester, [mark], [brush]);
    final view = c.viewManager.markViewMap[mark]!;
    final corner = _at(view, 1);
    brush.moveToSelection(c, view.coord.coord, Rect.fromPoints(corner - const Offset(20, 20), corner));
    await tester.pumpAndSettle();
    expect(result.datums.single.origin, 20);
    expect(c.dataManager.markDatums(mark).single.origin, 20);
  });

  testWidgets('跨视图按键联动，切换和移除时清理旧选框', (tester) async {
    final a = Cartesian();
    final b = Cartesian();
    final first = _points(coord: a);
    final second = _points(coord: b);
    final brush = BrushHighlightInteraction(
      brush: const Brush(),
      linkCoords: true,
      keyOf: (d) => d.rowDimData(Dim.style),
    );
    final c = await _pump(tester, [first, second], [brush], coords: [a, b]);
    final left = c.viewManager.markViewMap[first]!;
    final right = c.viewManager.markViewMap[second]!;
    brush.moveToSelection(c, a, Rect.fromCircle(center: _at(left, 0), radius: 10));
    expect(right.getAllElements().where((e) => e.containsState(NodeState.active)), hasLength(2));
    brush.moveToSelection(c, b, Rect.fromCircle(center: _at(right, 1), radius: 10));
    expect(left.coord.children.whereType<BrushView>().single.visible, isFalse);
    expect(left.getAllElements().where((e) => e.containsState(NodeState.active)), hasLength(2));
    brush.removeBrush();
    for (final element in [...left.getAllElements(), ...right.getAllElements()]) {
      expect(element.status, isEmpty);
    }
  });

  testWidgets('悬停按系列变换并还原原锚点', (tester) async {
    final mark = _points();
    final hover = ElementHoverScale(
      groupBy: (datum) => datum.rowDimData(Dim.style),
      transformOrigin: (e) => e.boundary.asRect.bottomCenter,
    );
    final c = await _pump(tester, [mark], [hover]);
    final view = c.viewManager.markViewMap[mark]!;
    hover.onHoverStart(
      c,
      GestureEvent(
        type: GestureType.hoverStart,
        rawEvent: PointerEnterEvent(position: _at(view, 0)),
      ),
    );
    final scaled = view.getAllElements().whereType<LeafElement>().where((e) => e.shape.scaleX > 1).toList();
    expect(scaled, hasLength(2));
    for (final element in scaled) {
      expect(element.shape.transformOrigin, element.boundary.asRect.bottomCenter);
    }
    hover.enable = false;
    expect(scaled.every((e) => e.shape.transformOrigin == null && e.shape.scaleX == 1), isTrue);
  });

  testWidgets('重排图例在堆叠前过滤，保留图例和原始数据', (tester) async {
    final data = ConstDataProvider([20, 30, 50]);
    final mark = IntervalMark<int>(
      dataProvider: data,
      encoders: [
        Encoder.of(
          dim: Dim.y,
          fieldName: 'value',
          accessor: (v, _) => v,
          scale: const ScaleSpec(domains: [0, 1], nice: false),
        ),
        Encoder.of(dim: Dim.style, fieldName: 'name', accessor: (v, _) => 'item$v'),
      ],
      transforms: const [
        StackMarkTransform(groupBy: []),
        NormalizeMarkTransform(groupBy: []),
      ],
    );
    final legend = LegendFilter(mode: LegendFilterMode.relayout);
    final c = await _pump(tester, [mark], [legend], coords: [Theta()]);
    final items = c.legendManager.legends.toList();
    final color = items.last.style;
    legend.setItemSelected(items.first, false);
    await c.dataManager.flushNow();
    await tester.pumpAndSettle();
    expect(data.value, [20, 30, 50]);
    expect(c.legendManager.legends, hasLength(3));
    expect(c.legendManager.legends.last.style, color);
    final visible = c.dataManager.markDatums(mark);
    expect(visible.map((e) => e.origin), [30, 50]);
    expect(visible.first.rowDimData(Dim.y0), 0);
    expect(visible.first.rowDimData(Dim.y1), closeTo(30 / 80, 1e-6));
    expect(visible.last.rowDimData(Dim.y1), 1);
    legend.selectAll();
    await c.dataManager.flushNow();
    await tester.pumpAndSettle();
    expect(c.dataManager.markDatums(mark).first.rowDimData(Dim.y1), closeTo(.2, 1e-6));
  });

  testWidgets('滑块和视口变动分轴适配范围，恢复时保留原定义域', (tester) async {
    final a = _points();
    final b = _points(factor: 2, scaleId: 'second');
    final coord = Cartesian(sliders: const [SliderSpec.x()]);
    final fit = ViewportAutoFitInteraction();
    final c = await _pump(tester, [a, b], [fit], coords: [coord]);
    final view = c.viewManager.coordView!;
    c.dispatchAction(c, SliderFilterAction(direction: AxisDim.x, range: NormalizedRange.of(0, .5)));
    await tester.pumpAndSettle();
    expect(c.scaleOf(a, Dim.y)!.domain, [10, 20]);
    expect(c.scaleOf(b, Dim.y)!.domain, [20, 40]);
    expect(c.scaleOf(a, Dim.x)!.domain, [0, 100]);
    expect(c.dataManager.markDatums(a), hasLength(4));
    view.xViewPort.zoomToRange(NormalizedRange.of(.5, 1));
    await tester.pumpAndSettle();
    expect(c.scaleOf(a, Dim.y)!.domain, [75, 90]);
    view.xViewPort.reset();
    await tester.pumpAndSettle();
    expect(c.scaleOf(a, Dim.y)!.domain, [0, 100]);
    expect(c.scaleOf(b, Dim.y)!.domain, [0, 100]);
  });

  testWidgets('初始目标等待异步数据，只自动定位一次', (tester) async {
    final data = ConstDataProvider<int>([]);
    final mark = PointMark<int>(
      dataProvider: data,
      encoders: [
        Encoder.of(dim: Dim.x, fieldName: 'x', accessor: (v, _) => v, scale: _scale),
        Encoder.of(dim: Dim.y, fieldName: 'y', accessor: (v, _) => v, scale: _scale),
      ],
    );
    final changes = <TooltipEvent>[];
    final tip = TooltipInteraction(initialTarget: const TooltipTarget.index(1), onChange: changes.add);
    final c = await _pump(tester, [mark], [tip]);
    expect(changes, isEmpty);
    data.setData([10, 20]);
    await c.dataManager.flushNow();
    await tester.pumpAndSettle();
    expect(changes.single.items.single.element.datum.origin, 20);
    c.controller.hideTooltip();
    data.setData([10, 40]);
    await c.dataManager.flushNow();
    await tester.pumpAndSettle();
    expect(changes, hasLength(1));
  });

  testWidgets('区间在视口边缘仅接触时排除，切换过滤后自适应可见数据', (tester) async {
    final data = ConstDataProvider([10, 30, 80, 40]);
    final mark = IntervalMark<int>(
      dataProvider: data,
      encoders: [
        Encoder.of(dim: Dim.x, fieldName: 'x', accessor: (_, i) => [i * 25, i * 25 + 25], scale: _scale),
        Encoder.of(dim: Dim.y, fieldName: 'y', accessor: (v, _) => v, scale: const ScaleSpec(nice: false)),
      ],
    );
    final fit = ViewportAutoFitInteraction();
    final c = await _pump(tester, [mark], [fit]);
    final vp = c.viewManager.coordView!.xViewPort;
    vp.setMaxZoom(10);
    vp.zoomToRange(NormalizedRange.of(0, .5));
    await tester.pumpAndSettle();
    expect(c.scaleOf(mark, Dim.y)!.domain, [0, 30]);
    vp.zoomToRange(NormalizedRange.of(.2, .55));
    await tester.pumpAndSettle();
    expect(c.scaleOf(mark, Dim.y)!.domain, [0, 80]);
    c.dispatchAction(c, SetFilterAction(filterId: 'test', marks: [mark], filter: (_, _, d) => d.origin != 80));
    await tester.pumpAndSettle();
    expect(c.scaleOf(mark, Dim.y)!.domain, [0, 30]);
    fit.enable = false;
    await tester.pumpAndSettle();
    expect(c.scaleOf(mark, Dim.y)!.domain, [0, 80]);
    expect(c.dataManager.markDatums(mark), hasLength(3));
    expect(data.value, [10, 30, 80, 40]);
  });

  testWidgets('分类轴局部可见的带参与自适应，静默选区不会触发回调', (tester) async {
    final data = ConstDataProvider([10, 30, 80, 40]);
    final mark = PointMark<int>(
      dataProvider: data,
      encoders: [
        Encoder.of(
          dim: Dim.x,
          fieldName: 'x',
          accessor: (_, i) => 'day$i',
          scale: const ScaleSpec(type: ScaleType.band, innerPadding: 0),
        ),
        Encoder.of(dim: Dim.y, fieldName: 'y', accessor: (v, _) => v, scale: _scale),
      ],
    );
    final results = <BrushSelection>[];
    final brush = BrushInteraction(
      brush: const Brush(mode: BrushMode.x),
      onBrushEnd: results.add,
    );
    final c = await _pump(tester, [mark], [ViewportAutoFitInteraction(), brush]);
    final coord = c.viewManager.coordView!;
    final box = coord.windowBox.shift(coord.globalOffset);
    final rect = Rect.fromPoints(box.topLeft + const Offset(5, 0), box.center - const Offset(5, 0));
    brush.moveToSelection(c, coord.coord, rect, notifyEvent: false);
    expect(results, isEmpty);
    brush.moveToSelection(c, coord.coord, rect);
    expect(results.single.rangeOf(mark, AxisDim.x), ('day0', 'day1'));
    expect(results.single.datums.map((d) => d.origin), [10, 30]);
    brush.removeBrush();
    coord.xViewPort.setMaxZoom(10);
    coord.xViewPort.zoomToRange(NormalizedRange.of(.2, .46));
    await tester.pumpAndSettle();
    expect(c.scaleOf(mark, Dim.y)!.domain, [10, 30]);
    data.setData([20, 40, 60, 90]);
    await c.dataManager.flushNow();
    await tester.pumpAndSettle();
    expect(c.scaleOf(mark, Dim.y)!.domain, [20, 40]);
  });

  testWidgets('没有滑块时程序缩放可扩大默认上限，禁用后恢复', (tester) async {
    final zoom = CoordZoomInteraction();
    final c = await _pump(tester, [_points()], [zoom]);
    final viewport = c.viewManager.coordView!.xViewPort;
    final limit = viewport.maxZoom;
    zoom.zoomTo(3);
    await tester.pumpAndSettle();
    expect(viewport.zoom, 3);
    zoom.enable = false;
    expect(viewport.maxZoom, limit);
  });

  testWidgets('程序缩放限制倍率并返回实际刻度间隔', (tester) async {
    final changes = <CoordZoomChange>[];
    final zoom = CoordZoomInteraction(maxZoom: 8, onZoomChange: changes.add);
    final c = await _pump(tester, [_points()], [zoom]);
    zoom.zoomTo(20);
    await tester.pumpAndSettle();
    expect(c.viewManager.coordView!.xViewPort.zoom, 8);
    expect(changes.last.factor, 8);
    expect(changes.last.interval, isA<num>());
    zoom.resetZoom();
    await tester.pumpAndSettle();
    expect(changes.last.factor, 1);
  });

  testWidgets('图例切换后更新共享 Tooltip 和焦点圆点，禁用系列不参与命中', (tester) async {
    final mark = _points();
    final legend = LegendFilter();
    final events = <TooltipEvent>[];
    final tip = TooltipInteraction(
      markFilter: (m) => identical(m, mark),
      shared: true,
      activeMarker: true,
      groupKey: (_, _) => 0,
      initialTarget: const TooltipTarget.index(0),
      onChange: events.add,
    );
    final c = await _pump(tester, [mark], [legend, tip]);
    expect(events.single.items, hasLength(4));
    legend.setItemSelected(legend.allLegends.last, false);
    await tester.pumpAndSettle();
    expect(events.last.items.map((i) => i.element.datum.origin), unorderedEquals([10, 75]));
    expect(_markers(tester), hasLength(2));
    expect(c.controller.showTooltip(const TooltipTarget.index(1)), isFalse);
    await tester.pumpAndSettle();
    expect(_markers(tester), isEmpty);
  });

  testWidgets('初始页仅在第一次收到非空图例时设置，并限制到有效页', (tester) async {
    final pager = _Pager();
    final legend = Legend(layout: LegendLayout.paged, pageSize: 1, initialPage: 5, pager: pager);
    final filter = LegendFilter();
    await _pump(tester, [_points()], [filter], legend: legend);
    expect(pager.details.pageIndex, 1);
    pager.details.previous();
    await tester.pumpAndSettle();
    filter.selectAll();
    await tester.pumpAndSettle();
    expect(pager.details.pageIndex, 0);
  });

  testWidgets('扇区围绕圆心缩放，自动手柄位于外弧终点', (tester) async {
    final mark = IntervalMark<int>(
      dataProvider: ConstDataProvider([20, 30, 50]),
      encoders: [
        Encoder.of(dim: Dim.y, fieldName: 'value', accessor: (v, _) => v, scale: _scale),
        Encoder.of(dim: Dim.style, fieldName: 'name', accessor: (v, _) => 'item$v'),
      ],
      transforms: const [StackMarkTransform(groupBy: [])],
    );
    final hover = ElementHoverScale();
    final edit = PointDragEditInteraction<int>(marks: [mark], axis: AxisDim.y, autoHandles: true);
    final c = await _pump(tester, [mark], [hover, edit], coords: [Theta()]);
    final view = c.viewManager.markViewMap[mark]!;
    final coord = view.coord as ThetaCoordView;
    final leaf = view.getAllElements().whereType<LeafElement>().first;
    final arc = leaf.attr as NormalizedArcAttr;
    final angle = coord.angleAt((arc.startAngle + arc.endAngle) / 2).radians;
    Offset at(double angle, double ratio) => view.localToGlobal(
      coord.coordCenter + Offset.fromDirection(angle, coord.radius.atT(arc.outerRadius) * ratio),
      includeScroll: true,
    );
    final pos = at(angle, .7);
    hover.onHoverStart(
      c,
      GestureEvent(
        type: GestureType.hoverStart,
        rawEvent: PointerEnterEvent(position: pos),
      ),
    );
    expect(leaf.shape.transformOrigin, coord.coordCenter);
    hover.enable = false;
    edit.onPoint(c, PointerHoverEvent(position: pos));
    await tester.pump();
    expect(_markers(tester).single.center, at(coord.angleAt(arc.endAngle).radians, 1));
  });

  for (final transposed in [false, true]) {
    testWidgets('自动手柄在堆叠分界处优先命中正确的行，转置=$transposed', (tester) async {
      final data = ConstDataProvider([25, 40]);
      final mark = IntervalMark<int>(
        dataProvider: data,
        encoders: [
          Encoder.of(dim: Dim.x, fieldName: 'key', accessor: (_, _) => 'group'),
          Encoder.of(dim: Dim.y, fieldName: 'value', accessor: (v, _) => v, scale: _scale),
          Encoder.of(dim: Dim.style, fieldName: 'series', accessor: (v, _) => 'row$v'),
        ],
        transforms: const [StackMarkTransform()],
      );
      final edit = PointDragEditInteraction<int>(marks: [mark], autoHandles: true, axis: AxisDim.y);
      final c = await _pump(tester, [mark], [edit], coords: [Cartesian(transposed: transposed)]);
      final view = c.viewManager.markViewMap[mark]!;
      final before = data.dataRevision;
      edit.onPoint(c, PointerHoverEvent(position: _at(view, 0)));
      await tester.pump();
      final marker = _markers(tester).single;
      expect(data.dataRevision, before);
      final delta = transposed ? const Offset(20, 0) : const Offset(0, -20);
      edit.onPoint(c, PointerDownEvent(position: marker.center));
      edit.onPoint(c, PointerMoveEvent(position: marker.center + delta));
      await tester.pump();
      expect(data.dataRevision, before);
      edit.onPoint(c, PointerUpEvent(position: marker.center + delta));
      await c.dataManager.flushNow();
      await tester.pumpAndSettle();
      expect(data[0], greaterThan(25));
      expect(data[1], 40);
      expect(_markers(tester), isEmpty);
    });
  }

  testWidgets('折线悬停显示同组全部顶点，离开时移除', (tester) async {
    final mark = LineMark<int>(
      dataProvider: ConstDataProvider([25, 50, 75]),
      encoders: [
        Encoder.of(dim: Dim.x, fieldName: 'x', accessor: (v, _) => v, scale: _scale),
        Encoder.of(dim: Dim.y, fieldName: 'y', accessor: (v, _) => v, scale: _scale),
      ],
    );
    final edit = PointDragEditInteraction<int>(marks: [mark], axis: AxisDim.y, autoHandles: true);
    final c = await _pump(tester, [mark], [edit]);
    final view = c.viewManager.markViewMap[mark]!;
    edit.onPoint(c, PointerHoverEvent(position: view.coord.windowBox.shift(view.coord.globalOffset).center));
    await tester.pump();
    expect(_markers(tester), hasLength(3));
    edit.onPoint(c, const PointerExitEvent());
    await tester.pump();
    expect(_markers(tester), isEmpty);
  });

  testWidgets('固定纵轴的视口适配保留刻度、最小留白和原始缩放限制', (tester) async {
    final mark = _points();
    final fit = ViewportAutoFitInteraction(useViewport: true, padding: .08, minPadding: 4);
    final c = await _pump(tester, [mark], [fit]);
    final view = c.viewManager.coordView!;
    final y = view.yViewPort;
    final originalLimit = y.maxZoom;
    view.xViewPort.setMaxZoom(20);
    view.xViewPort.zoomToRange(NormalizedRange.of(.15, .25));
    await tester.pumpAndSettle();
    expect(c.scaleOf(mark, Dim.y)!.domain, [0, 100]);
    expect(y.dataRange.start.value, closeTo(.76, .0001));
    expect(y.dataRange.end.value, closeTo(.84, .0001));
    view.xViewPort.zoomToRange(NormalizedRange.full);
    await tester.pumpAndSettle();
    expect(y.dataRange, NormalizedRange.full);
    expect(y.maxZoom, originalLimit);
    view.xViewPort.zoomToRange(NormalizedRange.of(.02, .25));
    await tester.pumpAndSettle();
    expect(y.zoom, greaterThan(1));
    fit.enable = false;
    await tester.pumpAndSettle();
    expect(y.dataRange, NormalizedRange.full);
    expect(y.maxZoom, originalLimit);
  });

  testWidgets('初始手柄保留样式，离开和提交编辑后跟随原行', (tester) async {
    final mark = _points();
    const color = Color(0xff336699);
    final edit = PointDragEditInteraction<int>(
      marks: [mark],
      axis: AxisDim.y,
      autoHandles: true,
      keepHandles: true,
      handleSize: 11,
      initialHandle: (row) => row == 75,
      handleStyle: (row) => const PaintStyle.fill(fillColor: color),
    );
    final c = await _pump(tester, [mark], [edit]);
    final view = c.viewManager.markViewMap[mark]!;
    final marker = _markers(tester).single;
    expect(marker.center, _at(view, 2));
    expect(marker.style.pickColor, color);
    expect(marker.radius, 5.5);
    edit.onPoint(c, PointerHoverEvent(position: _at(view, 1)));
    edit.onPoint(c, const PointerExitEvent());
    await tester.pump();
    final next = _markers(tester).single.center;
    expect(next, _at(view, 1));
    await tester.dragFrom(next + c.controller.viewLayoutObs.value.canvasOffset, const Offset(0, -30));
    await tester.pumpAndSettle();
    expect(_at(view, 1).dy, lessThan(next.dy));
    expect(_markers(tester).single.center, _at(view, 1));
    edit.enable = false;
    await tester.pumpAndSettle();
    expect(_markers(tester), isEmpty);
  });

  testWidgets('鱼眼合并连续悬停并执行自定义布局', (tester) async {
    final layout = _PointLayout();
    final mark = PointMark<int>(
      dataProvider: ConstDataProvider([25, 50, 75]),
      layoutTransform: layout,
      encoders: [
        Encoder.of(dim: Dim.x, fieldName: 'x', accessor: (v, _) => v, scale: _scale),
        Encoder.of(dim: Dim.y, fieldName: 'y', accessor: (v, _) => v, scale: _scale),
      ],
    );
    final fish = FisheyeInteraction(forceLayout: true);
    final c = await _pump(tester, [mark], [fish]);
    final view = c.viewManager.markViewMap[mark]!;
    final count = layout.calls;
    for (final row in [0, 1, 2]) {
      fish.onHoverUpdate(
        c,
        GestureEvent(
          type: GestureType.hoverMove,
          rawEvent: PointerHoverEvent(position: _at(view, row)),
        ),
      );
    }
    await tester.pumpAndSettle();
    expect(layout.calls, greaterThan(count));
    expect(fish.xFisheye.focus, closeTo(.75, .01));
    fish.enable = false;
    await tester.pumpAndSettle();
    expect(view.coord.coord.transform.whereType<FisheyeTransform>(), isEmpty);
  });
}

List<InteractionMarker> _markers(WidgetTester tester) => tester
    .widgetList<fw.CustomPaint>(find.byType(fw.CustomPaint))
    .map((w) => w.painter)
    .whereType<MarkerPainter>()
    .expand((p) => p.markers)
    .toList();

class _Pager implements LegendPager {
  late LegendPagerContext details;

  @override
  fw.Widget build(fw.BuildContext context, LegendPagerContext details) {
    this.details = details;
    return const fw.SizedBox.shrink();
  }
}

class _PointLayout extends PointLayout {
  int calls = 0;
  @override
  void layout(CoreMarkView view, List<MarkElement> elementList) {
    calls++;
    super.layout(view, elementList);
  }
}
