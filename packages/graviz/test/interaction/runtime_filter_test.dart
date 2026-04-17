import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';

void main() {
  testWidgets('运行时过滤条件按 AND 组合并可独立清除', (tester) async {
    final mark = _buildPointMark();
    final controller = ChartController();
    await _pumpChart(tester, controller, ChartOption(marks: [mark], interactions: const []));

    final context = controller.context!;
    context.dispatchAction(
      context,
      SetFilterAction(
        filterId: 'series-filter',
        marks: [mark],
        filter: (_, _, datum) => (datum.origin! as Map<String, Object>)['series'] == 'A',
      ),
    );
    context.dispatchAction(
      context,
      SetFilterAction(
        filterId: 'range-filter',
        marks: [mark],
        filter: (_, _, datum) => ((datum.origin! as Map<String, Object>)['x']! as num) >= 2,
      ),
    );

    expect(context.dataManager.allMarkDatums(mark), hasLength(4));
    expect(context.dataManager.markDatums(mark).map((datum) => datum.origin), [
      {'series': 'A', 'x': 3, 'y': 3},
    ]);

    context.dispatchAction(context, ClearFilterAction(filterId: 'range-filter'));
    expect(context.dataManager.markDatums(mark), hasLength(2));

    context.dispatchAction(context, ClearFilterAction(filterId: 'series-filter'));
    expect(context.dataManager.markDatums(mark), hasLength(4));

    await _disposeChart(tester, controller);
  });

  testWidgets('LegendFilter 按图例系列过滤渲染数据', (tester) async {
    final provider = _buildDataProvider();
    final mark = _buildPointMark(provider);
    final interaction = LegendFilter();
    final controller = ChartController();
    await _pumpChart(tester, controller, ChartOption(marks: [mark], interactions: [interaction]));

    final context = controller.context!;
    final item = context.legendManager.legends.firstWhere((item) => item.seriesKey.value == 'A');
    context.dispatchEvent(LegendItemClickEvent(item: item, legends: context.legendManager.legends.toList()));

    expect(
      context.dataManager.markDatums(mark).map((datum) => (datum.origin! as Map<String, Object>)['series']).toSet(),
      {'B'},
    );
    expect(context.legendManager.legends, hasLength(2));

    provider.add({'series': 'A', 'x': 4, 'y': 4});
    provider.add({'series': 'B', 'x': 5, 'y': 5});
    await tester.pumpAndSettle();
    expect(
      context.dataManager.markDatums(mark).map((datum) => (datum.origin! as Map<String, Object>)['series']).toSet(),
      {'B'},
    );
    expect(context.dataManager.allMarkDatums(mark), hasLength(6));

    interaction.selectAll();
    expect(context.dataManager.markDatums(mark), hasLength(6));

    await _disposeChart(tester, controller);
  });

  testWidgets('BrushFilter 按归一化区间过滤并在移除时恢复', (tester) async {
    final coord = Cartesian();
    final mark = _buildPointMark();
    final interaction = BrushFilterInteraction(
      brush: const Brush(mode: BrushMode.x, strategy: BrushHitStrategy.center),
    );
    final controller = ChartController();
    await _pumpChart(
      tester,
      controller,
      ChartOption(coord: [coord], marks: [mark], interactions: [interaction]),
    );

    final context = controller.context!;
    final coordView = context.viewManager.coordViewOf(coord)!;
    final allDatums = context.dataManager.allMarkDatums(mark).toList();
    final firstX = PositionPicker.pick(allDatums.first, context.scaleOf(mark, Dim.x), isX: true)!;
    final secondX = PositionPicker.pick(allDatums[1], context.scaleOf(mark, Dim.x), isX: true)!;
    final end = (firstX + secondX) / 2;
    final rect = const BrushSelectionMapper().pixelsOf(
      context,
      coordView,
      DomainRangeSelection(domainX: NormalizedRange(Normalized.zero, end), domainY: NormalizedRange.full),
    );

    interaction.moveToSelection(context, coord, rect);
    expect(context.dataManager.markDatums(mark), hasLength(1));

    interaction.removeBrush(c: context);
    expect(context.dataManager.markDatums(mark), hasLength(4));

    await _disposeChart(tester, controller);
  });

  testWidgets('BrushFilter series 保留命中数据所属的完整系列', (tester) async {
    final coord = Cartesian();
    final mark = _buildPointMark();
    final interaction = BrushFilterInteraction(
      brush: const Brush(mode: BrushMode.x, strategy: BrushHitStrategy.center, series: true),
    );
    final controller = ChartController();
    await _pumpChart(
      tester,
      controller,
      ChartOption(coord: [coord], marks: [mark], interactions: [interaction]),
    );

    final context = controller.context!;
    final coordView = context.viewManager.coordViewOf(coord)!;
    final allDatums = context.dataManager.allMarkDatums(mark).toList();
    final firstX = PositionPicker.pick(allDatums.first, context.scaleOf(mark, Dim.x), isX: true)!;
    final secondX = PositionPicker.pick(allDatums[1], context.scaleOf(mark, Dim.x), isX: true)!;
    final rect = const BrushSelectionMapper().pixelsOf(
      context,
      coordView,
      DomainRangeSelection(
        domainX: NormalizedRange(Normalized.zero, (firstX + secondX) / 2),
        domainY: NormalizedRange.full,
      ),
    );

    interaction.moveToSelection(context, coord, rect);
    expect(
      context.dataManager.markDatums(mark).map((datum) => (datum.origin! as Map<String, Object>)['series']).toSet(),
      {'A'},
    );
    expect(context.dataManager.markDatums(mark), hasLength(2));

    await _disposeChart(tester, controller);
  });
}

PointMark<Map<String, Object>> _buildPointMark([DataProvider<Map<String, Object>>? provider]) {
  return PointMark<Map<String, Object>>(
    encoders: [
      Encoder.of(dim: Dim.x, fieldName: 'x', accessor: (row, _) => row['x']),
      Encoder.of(dim: Dim.y, fieldName: 'y', accessor: (row, _) => row['y']),
      Encoder.of(dim: Dim.style, fieldName: 'series', accessor: (row, _) => row['series']),
    ],
    dataProvider: provider ?? _buildDataProvider(),
    animation: null,
  );
}

ConstDataProvider<Map<String, Object>> _buildDataProvider() {
  return ConstDataProvider([
    {'series': 'A', 'x': 0, 'y': 0},
    {'series': 'B', 'x': 1, 'y': 1},
    {'series': 'B', 'x': 2, 'y': 2},
    {'series': 'A', 'x': 3, 'y': 3},
  ]);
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
