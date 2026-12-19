import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide isTrue;

class _FakeContext extends Fake implements Context {}

PointMark<Map<String, Object?>> _makeMark(Cartesian coord) {
  return PointMark<Map<String, Object?>>(
    id: 'm',
    coordId: coord.id,
    dataProvider: ConstDataProvider([
      {'g': 'A', 'x': 1, 'y': 2},
      {'g': 'B', 'x': 2, 'y': 3},
      {'g': 'A', 'x': 3, 'y': 4},
    ]),
    encoders: [
      Encoder.of(dim: Dim.x, accessor: (d, _) => d['x']),
      Encoder.of(dim: Dim.y, accessor: (d, _) => d['y']),
    ],
  );
}

class _NaturalHeightNode extends ViewNode {
  _NaturalHeightNode(super.context);

  @override
  fw.Size onMeasure(LayoutReason reason, MeasureSpec widthSpec, MeasureSpec heightSpec) {
    final height = heightSpec.mode.isExactly ? heightSpec.size : 60.0;
    return fw.Size(widthSpec.size, height);
  }
}

void main() {
  testWidgets('ShapeWidget unmounts while a chart context is still bound', (tester) async {
    final coord = Cartesian(id: 'main');
    final option = ChartOption(marks: [_makeMark(coord)], coord: [coord], interactions: const [], toolTip: null);
    final controller = ChartController();
    fw.Widget host(bool showIcon) => fw.Directionality(
      textDirection: fw.TextDirection.ltr,
      child: fw.Stack(
        children: [
          fw.SizedBox(width: 400, height: 300, child: Chart(option, controller: controller)),
          if (showIcon)
            ShapeWidget(shape: ShapeSpec.rect, style: const PaintStyle.fill(), option: option, controller: controller),
        ],
      ),
    );
    await tester.pumpWidget(host(true));
    for (var frame = 0; frame < 5; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(controller.context, isNotNull);
    expect(find.descendant(of: find.byType(ShapeWidget), matching: find.byType(fw.CustomPaint)), findsOneWidget);
    await tester.pumpWidget(host(false));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const fw.SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('The legend icon uses the mark that supplied its shape', (tester) async {
    final coord = Cartesian();
    final first = _makeMark(coord);
    final iconMark = _makeMark(coord);
    const legend = Legend();
    final item = LegendItem(
      seriesKey: const SeriesKey(dim: Dim.series, value: 'B', index: 0),
      displayName: 'B',
      effectMarks: {first, iconMark},
      shapeMark: iconMark,
      shape: ShapeSpec.circle,
      style: const PaintStyle.fill(),
    );
    addTearDown(item.dispose);
    await tester.pumpWidget(
      fw.Directionality(
        textDirection: fw.TextDirection.ltr,
        child: fw.Center(
          child: fw.Builder(
            builder: (context) => legend.itemBuilder.build(
              context,
              LegendItemContext(
                item: item,
                selected: true,
                option: ChartOption(marks: [first], coord: [coord]),
                controller: null,
                legend: legend,
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.widget<ShapeWidget>(find.byType(ShapeWidget)).mark, same(iconMark));
  });

  test('Sibling facet rectangles over the same source coordinate have unique IDs', () {
    final coord = Cartesian(id: 'main');
    final option = ChartOption(
      marks: [_makeMark(coord)],
      coord: [coord],
      composition: SpaceFlex(
        children: [
          FlexItem(
            composition: FacetRect(id: 'a', fieldX: const CompositionField('g'), coord: [coord.id]),
          ),
          FlexItem(
            composition: FacetRect(id: 'b', fieldX: const CompositionField('g'), coord: [coord.id]),
          ),
        ],
      ),
    );
    final info = CompositionInfo.from(option);
    addTearDown(info.dispose);
    expect(info.coords.map((c) => c.id).toSet(), hasLength(4));
    expect(info.marks.map((m) => m.id).toSet(), hasLength(4));
  });

  test('Facet and unsplit chart can display the same source coordinate as siblings', () {
    final context = _FakeContext();
    final coord = Cartesian(id: 'main');
    final option = ChartOption(
      marks: [_makeMark(coord)],
      coord: [coord],
      composition: SpaceFlex(
        children: [
          FlexItem(
            composition: FacetRect(fieldX: const CompositionField('g'), coord: [coord.id]),
          ),
          FlexItem(composition: CoordComposition(coord.id)),
        ],
      ),
    );
    final info = CompositionInfo.from(option);
    addTearDown(info.dispose);
    final views = {for (final c in info.coords) c.id: ViewNode(context)};
    final root = info.composition.buildCompositionTree(context, views);
    addTearDown(root.dispose);
  });

  test('Nested composition keeps padding when its parent supplies layout params', () {
    final context = _FakeContext();
    final leaf = ViewNode(context);
    final root = SpaceFlex(
      children: [
        FlexItem(
          composition: SpaceLayer(
            padding: const fw.EdgeInsets.all(10),
            children: [
              LayerItem(child: CoordComposition('leaf')),
            ],
          ),
        ),
      ],
    ).buildCompositionTree(context, {'leaf': leaf});
    addTearDown(root.dispose);
    root.measure(LayoutReason.firstLayout, const MeasureSpec.exactly(200), const MeasureSpec.exactly(100));
    root.layout(LayoutReason.firstLayout, 0, 0, 200, 100);
    expect(leaf.bounds, const fw.Rect.fromLTWH(10, 10, 180, 80));
  });

  test('Facet buckets scan once per revision and refresh both cells after replacing a row', () async {
    var calls = 0;
    final coord = Cartesian(id: 'main');
    final sourceMark = _makeMark(coord);
    final provider = sourceMark.dataProvider;
    addTearDown(provider.dispose);
    final option = ChartOption(
      marks: [sourceMark],
      coord: [coord],
      composition: FacetRect(
        fieldX: CompositionField(
          'g',
          accessor: (row, _) {
            calls++;
            return (row as Map)['g'];
          },
        ),
        coord: [coord.id],
      ),
    );
    final info = CompositionInfo.from(option);
    addTearDown(info.dispose);
    calls = 0;
    for (final mark in info.marks) {
      await mark.dataProvider.init();
    }
    expect(calls, 3);
    expect(info.marks.map((mark) => mark.dataProvider.length), [2, 1]);

    calls = 0;
    final cellsUpdated = [for (final mark in info.marks) mark.dataProvider.commits.first];
    provider.setAt(0, {'g': 'B', 'x': 1, 'y': 2});
    await Future.wait(cellsUpdated);
    expect(calls, 3);
    expect(info.marks.map((mark) => mark.dataProvider.length), [1, 2]);
  });

  testWidgets('WrapColumn participates in ancestor intrinsic width', (tester) async {
    const target = fw.ValueKey('wrap');
    await tester.pumpWidget(
      const fw.Center(
        child: fw.IntrinsicWidth(
          child: WrapColumn(key: target, children: [fw.SizedBox(width: 80, height: 20)]),
        ),
      ),
    );
    expect(tester.getSize(find.byKey(target)).width, 80);
  });

  testWidgets('Chart mounts the tooltip overlay only for TooltipInteraction', (tester) async {
    Future<void> pumpChart(List<Interaction>? interactions) async {
      final coord = Cartesian();
      final option = ChartOption(marks: [_makeMark(coord)], coord: [coord], interactions: interactions);
      await tester.pumpWidget(fw.Directionality(textDirection: fw.TextDirection.ltr, child: Chart(option)));
      await tester.pumpAndSettle();
    }

    await pumpChart(const []);
    expect(find.byType(TooltipWidget), findsNothing);
    await pumpChart(null);
    expect(find.byType(TooltipWidget), findsOneWidget);
    final overlay = tester.widget<TooltipWidget>(find.byType(TooltipWidget));
    final chart = tester.widget<Chart>(find.byType(Chart));
    expect(overlay.option, same(chart.option));
    expect(overlay.controller, same(chart.option.context!.controller));
    await pumpChart([ElementHighlight()]);
    expect(find.byType(TooltipWidget), findsNothing);
  });

  testWidgets('TooltipInteraction follows the mouse, changes content and hides on exit', (tester) async {
    final coord = Cartesian();
    final interaction = TooltipInteraction(shared: true, clickLock: true);
    final controller = ChartController();
    addTearDown(controller.dispose);
    const padding = fw.EdgeInsets.only(left: 32, top: 24);
    const spec = Tooltip(transitionDuration: Duration.zero, padding: fw.EdgeInsets.zero);
    final option = ChartOption(
      marks: [_makeMark(coord)],
      coord: [coord],
      interactions: [interaction, PointDragEditInteraction()],
      padding: padding,
      toolTip: spec,
    );
    await tester.pumpWidget(
      fw.Directionality(textDirection: fw.TextDirection.ltr, child: Chart(option, controller: controller)),
    );
    await tester.pumpAndSettle();
    final overlay = tester.widget<TooltipWidget>(find.byType(TooltipWidget));
    expect(overlay.controller, same(controller));
    final stack = tester.widget<fw.Stack>(
      find.ancestor(of: find.byWidget(overlay), matching: find.byType(fw.Stack)).first,
    );
    expect((stack.children.last as fw.IgnorePointer).child, same(overlay));
    final context = controller.context!;
    final view = context.viewManager.coordView!;
    final anchor = view.windowBox.center + view.globalOffset;
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer();
    addTearDown(mouse.removePointer);
    await mouse.moveTo(padding.topLeft + anchor);
    await tester.pumpAndSettle();
    final content = find.byType(TooltipContentLayout);
    expect(tester.getTopLeft(content), padding.topLeft + anchor + spec.gap);
    expect(find.descendant(of: content, matching: find.text('3')), findsOneWidget);

    final nearby = padding.topLeft + anchor + const fw.Offset(14, 16);
    await mouse.moveTo(nearby);
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.getTopLeft(content), nearby + spec.gap);

    final next = padding.topLeft + anchor - fw.Offset(view.windowBox.width * 0.4, 0);
    await mouse.moveTo(next);
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.getTopLeft(content), next + spec.gap);
    expect(find.descendant(of: content, matching: find.text('3')), findsNothing);
    expect(find.descendant(of: content, matching: find.text('2')), findsOneWidget);

    await mouse.down(next);
    await mouse.up();
    await mouse.moveTo(nearby);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(content), next + spec.gap);
    expect(find.descendant(of: content, matching: find.text('2')), findsOneWidget);

    await mouse.down(nearby);
    await mouse.up();
    await mouse.moveTo(padding.topLeft + anchor);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(content), padding.topLeft + anchor + spec.gap);
    expect(find.descendant(of: content, matching: find.text('3')), findsOneWidget);

    await mouse.moveTo(fw.Offset.zero);
    await tester.pumpAndSettle();
    expect(content, findsNothing);
  });

  testWidgets('Tooltip bounds its content height and includes the title width', (tester) async {
    final coord = Cartesian(id: 'tooltip-content');
    final mark = _makeMark(coord);
    final option = ChartOption(marks: [mark], coord: [coord], interactions: const [], toolTip: null);
    final controller = ChartController();
    final key = fw.GlobalKey<TooltipWidgetState>();
    await tester.pumpWidget(
      fw.Directionality(
        textDirection: fw.TextDirection.ltr,
        child: fw.Stack(
          children: [
            fw.SizedBox(width: 400, height: 300, child: Chart(option, controller: controller)),
            TooltipWidget(key: key, option: option, controller: controller),
          ],
        ),
      ),
    );
    await tester.pump();
    final spec = Tooltip(
      transitionDuration: Duration.zero,
      minWidth: 0,
      maxWidth: 200,
      maxHeight: 50,
      padding: fw.EdgeInsets.zero,
      itemBuilder: (_, _) => const fw.SizedBox(width: 20, height: 100),
    );
    final element = LeafElement(
      controller.context!,
      datum: Datum('tooltip-item', mark: mark, markIndex: 0, rowData: DataRow(index: 0), index: 0),
    );
    addTearDown(element.dispose);
    final item = TooltipItem(
      title: '',
      element: element,
      markIndex: 0,
      value: 1,
      titleStyle: const fw.TextStyle(),
      desc: '',
      shape: ShapeSpec.rect,
      style: const PaintStyle.fill(),
      descStyle: const fw.TextStyle(),
    );
    key.currentState!.tooltipObs.value = TooltipMenu(
      option,
      spec,
      const Offset(50, 40),
      [item],
      title: 'Long tooltip title',
      titleStyle: const fw.TextStyle(fontSize: 12),
    );
    await tester.pump();
    final size = tester.getSize(find.byType(TooltipContentLayout));
    expect(size.height, 50);
    expect(size.width, greaterThan(20));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const fw.SizedBox.shrink());
    controller.dispose();
  });

  test('Unconfined tooltip uses a finite offset for a non-finite anchor', () {
    final option = ChartOption(marks: []);
    final position = TooltipAnchor.resolvePosition(
      menu: TooltipMenu(option, const Tooltip(confine: false), const Offset(double.nan, double.nan), const []),
      anchorOffset: Offset.zero,
      parentSize: const fw.Size(300, 200),
      childSize: const fw.Size(100, 50),
    );
    expect(position.isFinite, isTrue);
  });

  test('LinearLayout measures zero-size weighted child again when fixed content uses all room', () {
    final context = _FakeContext();
    final layout = LinearLayout(context);
    final child = _NaturalHeightNode(context);
    addTearDown(layout.dispose);
    layout.addViewInner(
      ViewNode(context),
      relayout: false,
      layoutParams: LinearLayoutParams(height: SizeParams.exactly(100)),
    );
    layout.addViewInner(
      child,
      relayout: false,
      layoutParams: LinearLayoutParams(height: SizeParams.exactly(0), weight: 1),
    );
    layout.measure(LayoutReason.firstLayout, const MeasureSpec.exactly(100), const MeasureSpec.atMost(100));
    layout.layout(LayoutReason.firstLayout, 0, 0, layout.width, layout.height);
    expect(child.height, 0);
  });

  testWidgets('Cartesian allocates distinct default specifications to two same-direction axes', (tester) async {
    final coord = Cartesian(
      id: 'two-axes',
      axisStyles: const [
        AxisSpec.ofX(align: Align.start, offset: 3),
        AxisSpec.ofX(align: Align.start, offset: 19),
      ],
    );
    final controller = ChartController();
    PointMark<Map<String, int>> mark(String id) => PointMark<Map<String, int>>(
      id: id,
      coordId: coord.id,
      encoders: [
        Encoder.of(dim: Dim.x, scaleId: id, accessor: (row, _) => row['x']),
        Encoder.of(dim: Dim.y, accessor: (row, _) => row['y']),
      ],
      dataProvider: ConstDataProvider([
        {'x': 1, 'y': 2},
        {'x': 3, 'y': 4},
      ]),
    );
    final option = ChartOption(marks: [mark('a'), mark('b')], coord: [coord], interactions: const []);
    await tester.pumpWidget(
      fw.Directionality(
        textDirection: fw.TextDirection.ltr,
        child: fw.SizedBox(width: 400, height: 300, child: Chart(option, controller: controller)),
      ),
    );
    await tester.pump();
    final axes = controller.context!.viewManager.coordView!.axisViewList.where((axis) => axis.encoder.dim.isX).toList();
    expect(axes, hasLength(2));
    expect(axes.map((axis) => axis.axisSpec.offset), unorderedEquals([3, 19]));
    await tester.pumpWidget(const fw.SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('Tooltip changes content without remounting and animates nearby targets', (tester) async {
    final coord = Cartesian(id: 'tooltip');
    final option = ChartOption(marks: [_makeMark(coord)], coord: [coord], interactions: const [], toolTip: null);
    final controller = ChartController();
    final key = fw.GlobalKey<TooltipWidgetState>();
    await tester.pumpWidget(
      fw.Directionality(
        textDirection: fw.TextDirection.ltr,
        child: fw.Stack(
          children: [
            fw.SizedBox(width: 400, height: 300, child: Chart(option, controller: controller)),
            TooltipWidget(key: key, option: option, controller: controller),
          ],
        ),
      ),
    );
    await tester.pump();
    const spec = Tooltip(transitionDuration: Duration(milliseconds: 200));
    key.currentState!.tooltipObs.value = TooltipMenu(option, spec, const Offset(50, 40), const [], title: 'AAAA');
    await tester.pumpAndSettle();
    final before = tester.getTopLeft(find.text('AAAA')).dx;
    final oldLayout = tester.renderObject(find.byType(MeasureSize));
    key.currentState!.tooltipObs.value = TooltipMenu(option, spec, const Offset(65, 40), const [], title: 'BBBB');
    await tester.pump();
    expect(tester.renderObject(find.byType(MeasureSize)), same(oldLayout));
    await tester.pump(const Duration(milliseconds: 80));
    final mid = tester.getTopLeft(find.text('BBBB')).dx;
    expect(mid, greaterThan(before));
    expect(mid, lessThan(before + 15));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('BBBB')).dx, closeTo(before + 15, 0.01));
    await tester.pumpWidget(const fw.SizedBox.shrink());
    controller.dispose();
  });

  test('Changing zIndex preserves insertion order for LinearLayout', () {
    final context = _FakeContext();
    final layout = LinearLayout(context);
    final first = ViewNode(context);
    final second = ViewNode(context);
    addTearDown(layout.dispose);
    for (final child in [first, second]) {
      layout.addViewInner(child, relayout: false, layoutParams: LinearLayoutParams(height: SizeParams.exactly(30)));
    }
    first.zIndex = 10;
    layout.measure(LayoutReason.firstLayout, const MeasureSpec.exactly(100), const MeasureSpec.exactly(100));
    layout.layout(LayoutReason.firstLayout, 0, 0, layout.width, layout.height);
    expect(first.top, 0);
    expect(second.top, 30);
  });

  test('Time formatter preserves the report examples without additional quoting', () {
    const format = TimeFormatter();
    final date = DateTime(2026, 12, 11, 1, 30, 22);
    expect(
      [
        format.format(date, const FormatHint(pattern: 'dd days')),
        format.format(date, const FormatHint(pattern: 'mm min')),
      ],
      ['11 days', '30 min'],
    );
    expect(format.format(date, const FormatHint(pattern: "dd MMM 'at' HH:mm")), '11 Dec at 01:30');
    expect(format.format(date, const FormatHint(pattern: 'yyyyMMddTHHmmssZ')), '20261211T013022Z');
    expect(format.format(date, const FormatHint(pattern: "H 'o''clock'")), "1 o'clock");
  });
}
