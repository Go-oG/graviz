import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide isTrue;

final _bar = find.byKey(const fw.ValueKey('graviz-continuous-legend-gradient'));
final _start = find.byKey(const fw.ValueKey('graviz-continuous-legend-start'));
final _end = find.byKey(const fw.ValueKey('graviz-continuous-legend-end'));

const _colors = [fw.Color(0xff2657eb), fw.Color(0xffff9017)];
const _item = ContinuousLegendItem(
  dim: Dim.style,
  min: 0,
  max: 100,
  minLabel: '0',
  maxLabel: '100',
  gradient: fw.LinearGradient(colors: _colors),
);

fw.Widget _host(fw.Widget child) => fw.Directionality(
  textDirection: fw.TextDirection.ltr,
  child: fw.Center(child: child),
);

void main() {
  testWidgets('水平连续图例预览后提交，双端筛选不影响其他通道，恢复全选仅移除图例过滤器', (tester) async {
    final mark = PointMark<int>(
      dataProvider: constData([0, 25, 50, 75, 100]),
      encoders: [
        Encoder.of(dim: Dim.x, accessor: (row, _) => row),
        Encoder.of(dim: Dim.y, accessor: (row, _) => row),
        Encoder.of(
          dim: Dim.style,
          accessor: (row, _) => row,
          scale: const ScaleSpec(type: ScaleType.color, domains: [0, 100], ranges: _colors),
        ),
      ],
    );
    final other = PointMark<int>(
      dataProvider: constData([0, 100]),
      encoders: [
        Encoder.of(dim: Dim.x, accessor: (row, _) => row),
        Encoder.of(dim: Dim.y, accessor: (row, _) => row),
      ],
    );
    final option = ChartOption(
      marks: [mark, other],
      interactions: const [],
      legend: const Legend(continuous: ContinuousLegendSpec(filterable: true)),
    );
    await tester.pumpWidget(_host(Chart(option)));
    await tester.pumpAndSettle();
    final context = option.context!;
    final manager = context.dataManager;
    Iterable<Object?> visible() => manager.markDatums(mark).map((d) => d.rowDimData(Dim.style));
    expect(tester.getSize(_bar), const fw.Size(160, 12));
    final gesture = await tester.startGesture(tester.getCenter(_start));
    await gesture.moveBy(const fw.Offset(40, 0));
    await tester.pump();
    expect(find.text('25'), findsOneWidget);
    expect(visible(), [0, 25, 50, 75, 100]);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(visible(), [25, 50, 75, 100]);
    await tester.drag(_end, const fw.Offset(-40, 0));
    await tester.pumpAndSettle();
    expect(visible(), [25, 50, 75]);
    expect(manager.markDatums(other), hasLength(2));

    context.dispatchAction(
      context,
      SetFilterAction(
        filterId: 'other',
        marks: [mark],
        filter: (_, _, datum) => datum.rowDimData(Dim.style) != 50,
      ),
    );
    await tester.drag(_start, const fw.Offset(-100, 0));
    await tester.pumpAndSettle();
    await tester.drag(_end, const fw.Offset(100, 0));
    await tester.pumpAndSettle();
    expect(visible(), [0, 25, 75, 100]);
    expect(manager.allMarkDatums(mark), hasLength(5));
  });

  testWidgets('左侧竖排连续图例实时筛选 y，数据值域改变后同步重置手柄和过滤条件', (tester) async {
    final source = constData([0, 25, 50, 75, 100]);
    final mark = PointMark<int>(
      dataProvider: source,
      encoders: [
        Encoder.of(dim: Dim.x, accessor: (row, _) => row),
        Encoder.of(dim: Dim.y, accessor: (row, _) => row),
      ],
    );
    final option = ChartOption(
      marks: [mark],
      interactions: const [],
      legend: const Legend(
        position: Position.left,
        direction: AxisDir.vertical,
        continuous: ContinuousLegendSpec(dim: Dim.y, filterable: true, filterOnDrag: true, ticks: [0, 50, 100]),
      ),
    );
    await tester.pumpWidget(_host(Chart(option)));
    await tester.pumpAndSettle();
    final manager = option.context!.dataManager;
    expect(tester.getSize(_bar), const fw.Size(12, 160));
    expect(tester.getCenter(find.text('50')).dy, tester.getCenter(_bar).dy);
    expect(tester.getCenter(_start).dy, tester.getTopLeft(_bar).dy);
    final gesture = await tester.startGesture(tester.getCenter(_start));
    await gesture.moveBy(const fw.Offset(0, 40));
    await tester.pump();
    expect(manager.markDatums(mark).map((d) => d.origin), [25, 50, 75, 100]);
    await gesture.up();
    await tester.pumpAndSettle();
    await tester.drag(_end, const fw.Offset(0, -40));
    await tester.pumpAndSettle();
    expect(manager.markDatums(mark).map((d) => d.origin), [25, 50, 75]);

    source.setAt(4, 300);
    await manager.flushNow();
    await tester.pumpAndSettle();
    expect(manager.markDatums(mark).map((d) => d.origin), [0, 25, 50, 75, 300]);
    expect(tester.getCenter(_start).dy, tester.getTopLeft(_bar).dy);
    expect(tester.getCenter(_end).dy, tester.getBottomRight(_bar).dy);
  });

  testWidgets('自定义手柄、蒙层和刻度，固定一侧后仍可拖动另一侧', (tester) async {
    const decoration = fw.BoxDecoration(color: fw.Color(0xff651fff), shape: fw.BoxShape.circle);
    const inactive = fw.Color(0x55000000);
    const tick = fw.Color(0xffaaccff);
    final changes = <(double, double)>[];
    await tester.pumpWidget(
      _host(
        ContinuousLegendView(
          item: _item,
          spec: ContinuousLegendSpec(
            size: const fw.Size(200, 10),
            startHandle: const ContinuousLegendHandle(
              draggable: false,
              size: fw.Size.square(16),
              decoration: decoration,
            ),
            endHandle: const ContinuousLegendHandle(size: fw.Size(8, 24)),
            borderRadius: const fw.BorderRadius.all(fw.Radius.circular(5)),
            inactiveColor: inactive,
            tickColor: tick,
            tickWidth: 2,
            labelGap: 4,
            ticks: const [0, 50, 50, double.nan, 100, 120],
            formatter: (v) => '$v%',
          ),
          direction: AxisDir.horizontal,
          fallbackLabelStyle: const LabelStyle(),
          onRangeChanged: (v) => changes.add((v.start, v.end)),
        ),
      ),
    );
    expect(tester.getSize(_start), const fw.Size.square(16));
    expect(tester.getSize(_end), const fw.Size(8, 24));
    expect(
      tester.widget<fw.DecoratedBox>(find.descendant(of: _start, matching: find.byType(fw.DecoratedBox))).decoration,
      decoration,
    );
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('120%'), findsNothing);
    final ticks = find.byWidgetPredicate((w) => w is fw.ColoredBox && w.color == tick);
    expect(ticks, findsNWidgets(3));
    expect(tester.getSize(ticks.first).width, 2);
    await tester.drag(_start, const fw.Offset(50, 0));
    await tester.pumpAndSettle();
    expect(changes, isEmpty);
    await tester.dragFrom(tester.getCenter(_end) + const fw.Offset(2, 0), const fw.Offset(-50, 0));
    await tester.pumpAndSettle();
    expect(changes, [(0.0, 75.0)]);
    final mask = find.byWidgetPredicate((w) => w is fw.ColoredBox && w.color == inactive);
    expect(tester.getSize(mask), const fw.Size(50, 10));
  });

  testWidgets('越界时手柄不交叉，重合后可重新分开，实时拖动松手不重复提交', (tester) async {
    final changes = <(double, double)>[];
    await tester.pumpWidget(
      _host(
        ContinuousLegendView(
          item: _item,
          spec: const ContinuousLegendSpec(filterOnDrag: true),
          direction: AxisDir.horizontal,
          fallbackLabelStyle: const LabelStyle(show: false),
          onRangeChanged: (v) => changes.add((v.start, v.end)),
        ),
      ),
    );
    expect(find.byType(fw.Text), findsNothing);
    await tester.drag(_start, const fw.Offset(200, 0));
    await tester.pumpAndSettle();
    expect(changes.last, (100.0, 100.0));
    final gesture = await tester.startGesture(tester.getCenter(_end));
    await gesture.moveBy(const fw.Offset(-40, 0));
    await tester.pump();
    expect(changes.last, (75.0, 100.0));
    final count = changes.length;
    await gesture.up();
    await tester.pumpAndSettle();
    expect(changes, hasLength(count));
    await tester.tapAt(tester.getCenter(_bar));
    await tester.pumpAndSettle();
    expect(changes.last, (50.0, 100.0));
  });

  testWidgets('手柄可通过键盘微调，语义值反映当前选区', (tester) async {
    final changes = <(double, double)>[];
    await tester.pumpWidget(
      _host(
        ContinuousLegendView(
          item: _item,
          spec: const ContinuousLegendSpec(),
          direction: AxisDir.horizontal,
          fallbackLabelStyle: const LabelStyle(),
          onRangeChanged: (v) => changes.add((v.start, v.end)),
        ),
      ),
    );
    final handle = find.descendant(of: _start, matching: find.byType(fw.DecoratedBox));
    fw.Focus.of(tester.element(handle), createDependency: false).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(changes, [(5.0, 100.0)]);
    expect(tester.getSemantics(_start).value, '5');
  });

  testWidgets('只读、无效范围和非数值范围不显示手柄', (tester) async {
    for (final min in [0, 100, double.nan, 'low']) {
      await tester.pumpWidget(
        _host(
          ContinuousLegendView(
            item: ContinuousLegendItem(
              dim: Dim.y,
              min: min,
              max: 100,
              minLabel: 'min',
              maxLabel: 'max',
              gradient: _item.gradient,
            ),
            spec: ContinuousLegendSpec(filterable: min != 0),
            direction: AxisDir.vertical,
            fallbackLabelStyle: const LabelStyle(),
          ),
        ),
      );
      expect(_bar, findsOneWidget);
      expect(_start, findsNothing);
      expect(_end, findsNothing);
      expect(find.text('min'), findsOneWidget);
    }
  });
}
