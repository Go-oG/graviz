import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';

AxisShowData _visible(Scale scale, double start, double end, {ScaleSpec spec = const ScaleSpec(), AxisSpec? axis}) {
  return AxisHelper.calculate(scale, axis, spec, NormalizedRange.of(start, end), includeBuffer: false);
}

void main() {
  test('线性轴只对当前窗口取刻度，平移和复位不改变原比例尺', () {
    final scale = LinearScale(domain: [0, 100]);
    final full = _visible(scale, 0, 1);
    expect(full.ticks.map((t) => t.value), [0, 20, 40, 60, 80, 100]);
    expect(_visible(scale, 0.25, 0.75).ticks.map((t) => t.value), [30, 40, 50, 60, 70]);

    final zoomed = _visible(scale, 0.4, 0.5);
    expect(zoomed.ticks.map((t) => t.value), [40, 42, 44, 46, 48, 50]);
    expect(zoomed.labels.map((l) => l.label), ['40', '42', '44', '46', '48', '50']);
    expect(zoomed.labels.map((l) => l.scaleData.pos), [0.4, 0.42, 0.44, 0.46, 0.48, 0.5]);
    expect(zoomed.splitLines, zoomed.ticks);
    expect(zoomed.splitAreas, zoomed.bands);
    expect(zoomed.bands, hasLength(5));
    expect(zoomed.ticks.first.tick.band, zoomed.bands.first);
    expect(_visible(scale, 0.411, 0.511).ticks.map((t) => t.value), [42, 44, 46, 48, 50]);
    expect(_visible(scale, 0, 1), full);
    expect(scale.domain, [0, 100]);
    expect(scale.tickCount, 5);
  });

  test('时间轴可从天细化到小时、分钟，刻度使用原始时间坐标', () {
    final start = DateTime.utc(2026, 1, 1);
    final scale = TimeScale(startTime: start, endTime: DateTime.utc(2026, 1, 11), utc: true);
    final hours = _visible(scale, 0.4, 0.5);
    expect(hours.ticks.map((t) => t.value), [for (var h = 0; h <= 24; h += 6) DateTime.utc(2026, 1, 5, h)]);
    expect(hours.labels.map((l) => l.label), contains('01-05 06:00'));
    final minutes = _visible(scale, 0.4, 0.4 + 1 / 240);
    expect(minutes.labels.map((l) => l.label), ['00:00', '00:15', '00:30', '00:45', '01:00']);
    for (final tick in minutes.ticks) {
      expect(tick.tick.pos, scale.map(tick.value as DateTime));
    }
    expect(scale.timeUnit, TimeUnit.day);
    expect(_visible(scale, 0, 1).labels.first.label, '01-01');
  });

  test('时间轴不在留白中产生刻度，秒级轴可以继续细分到毫秒', () {
    final scale = TimeScale(
      startTime: DateTime.utc(2026),
      endTime: DateTime.utc(2026, 1, 1, 0, 0, 10),
      timeUnit: TimeUnit.second,
      range: [0.1, 0.9],
      utc: true,
    );
    expect(_visible(scale, 0, 0.05).ticks, isEmpty);
    final data = _visible(scale, 0.42, 0.5);
    expect(data.labels.map((label) => label.label), ['04.000', '04.200', '04.400', '04.600', '04.800', '05.000']);
    expect(data.ticks.map((tick) => tick.tick.index), [0, 1, 2, 3, 4, 5]);
  });

  test('带边距的反向比例尺和非线性比例尺按原映射定位', () {
    final reverse = LinearScale(domain: [100, 0], range: [0.1, 0.9]);
    final result = _visible(reverse, 0.42, 0.5);
    expect(result.ticks.map((t) => t.value), [60, 58, 56, 54, 52, 50]);
    for (final scale in <ContinuousScale<num, num>>[
      PowScale(domain: [0, 100]),
      LogScale(domain: [1, 10000]),
      SequentialScale(domain: [0, 100]),
      DivergingScale(domain: [0, 20, 100]),
    ]) {
      final data = _visible(scale, 0.42, 0.46);
      expect(data.ticks.length, greaterThan(1), reason: scale.runtimeType.toString());
      for (final tick in data.ticks) {
        expect(tick.tick.pos, closeTo(scale.map(tick.value as num)!, 1e-10));
        expect(data.visibleRange.contains(tick.tick.pos), true);
      }
    }
  });

  test('放大时保留期望分段数、间隔限制和自定义标签', () {
    final scale = LinearScale(domain: [0, 100]);
    final axis = AxisSpec.ofX(label: AxisLabel(formatter: (v) => 'x=${(v as num).toInt()}'));
    final data = _visible(scale, 0.4, 0.5, spec: const ScaleSpec(splitCount: 2), axis: axis);
    expect(data.labels.map((l) => l.label), ['x=40', 'x=45', 'x=50']);
    expect(data.ticks.map((t) => t.label), data.labels.map((l) => l.label));
    for (final spec in [const ScaleSpec(interval: 5), const ScaleSpec(minInterval: 5)]) {
      expect(_visible(scale, 0.4, 0.5, spec: spec).ticks.map((t) => t.value), [40, 45, 50]);
    }
    expect(_visible(scale, 0.4, 0.5, spec: const ScaleSpec(maxInterval: 1)).ticks, hasLength(11));
  });

  test('自定义刻度算法接收的是可见数据范围', () {
    final scale = LinearScale(domain: [0, 100], tickMethod: _MidpointTicks());
    final data = _visible(scale, 0.15, 0.25);
    expect(data.ticks.map((t) => t.value), [15, 20, 25]);
    expect(scale.getTicks(), [0, 50, 100]);
  });

  test('深度放大后小数和紧凑计数法不会产生重复的默认标签', () {
    for (final scale in [
      LinearScale(domain: [0, 10]),
      LinearScale(domain: [1000, 11000]),
    ]) {
      final data = _visible(scale, 0.5, 0.5005);
      expect(data.labels.length, greaterThan(2));
      expect(data.labels.map((l) => l.label).toSet(), hasLength(data.labels.length));
    }
  });

  test('缓冲区只增加邻近刻度，分类轴继续使用原始分类', () {
    final scale = LinearScale(domain: [0, 100]);
    final visible = NormalizedRange.of(0.4, 0.5);
    final data = AxisHelper.calculateDomains(
      scale,
      axisSpec: null,
      scaleSpec: const ScaleSpec(),
      visibleRange: visible,
    );
    expect(data.ticks.map((t) => t.value), [38, 40, 42, 44, 46, 48, 50, 52]);
    final band = BandScale(domain: ['a', 'b', 'c', 'd'], range: [0, 1]);
    final categories = _visible(band, 0.3, 0.7);
    expect(categories.labels.map((l) => l.value), ['b', 'c']);
    expect(categories.labels.map((l) => l.scaleData.index), [1, 2]);
  });

  testWidgets('纵轴为放大后的小数标签重新预留宽度，复位后恢复', (tester) async {
    final view = await _pump(tester, Cartesian(), [_points()]);
    final axis = view.axisViewList.singleWhere((a) => a.axisDim == AxisDim.y);
    final initialWidth = axis.width;
    view.yViewPort.setMaxZoom(10000);
    view.yViewPort.zoomToRange(NormalizedRange.of(0.49995, 0.50005));
    await tester.pumpAndSettle();
    expect(axis.splitLineMap.keys.map((t) => t.label), contains('50.002'));
    expect(axis.width, greaterThan(initialWidth));
    view.yViewPort.reset();
    await tester.pumpAndSettle();
    expect(axis.width, initialWidth);
  });

  testWidgets('多轴同步沿用主轴刻度位置，并用新的时间精度标注副轴', (tester) async {
    final view = await _pump(tester, Cartesian(syncAxisTicks: true), [
      _points(),
      PointMark<int>(
        dataProvider: ConstDataProvider([0, 5, 10]),
        animation: AnimationSpec.none,
        encoders: [
          Encoder.of(
            dim: Dim.x,
            scaleId: 'time',
            accessor: (n, _) => DateTime(2026, 1, n + 1),
            scale: const ScaleSpec(timeUnit: TimeUnit.day),
          ),
          Encoder.of(dim: Dim.y, fieldName: 'y', accessor: (n, _) => n),
        ],
      ),
    ]);
    final axes = view.axisViewList.where((a) => a.axisDim.isX).toList();
    expect(axes, hasLength(2));
    view.xViewPort.setMaxZoom(10);
    view.xViewPort.zoomToRange(NormalizedRange.of(0.4, 0.5));
    await tester.pumpAndSettle();
    final time = axes.singleWhere((axis) => axis.axisScale is TimeScale);
    final ticks = time.splitLineMap.keys;
    final numeric = axes.singleWhere((axis) => axis.axisScale is LinearScale);
    expect(ticks.map((t) => t.tick.pos), numeric.splitLineMap.keys.map((t) => t.tick.pos));
    expect(ticks.length, greaterThan(2));
    expect(ticks.map((t) => t.label).toSet(), hasLength(ticks.length));
    expect(ticks.any((t) => t.label.contains(':')), true);
  });

  for (final coord in [
    Parallel(axisStyles: const [AxisSpec.ofY(splitLine: SplitLine())]),
    Polar(),
  ]) {
    testWidgets('${coord.type} 投影窗口框选后更新连续轴，重置后恢复', (tester) async {
      final zoom = BrushZoomInteraction();
      final view = await _pump(tester, coord, [_points()], interactions: [zoom]);
      final axis = view.axisViewList.singleWhere((a) => a.axisDim == AxisDim.y);
      final plot = view.windowBox.shift(view.globalOffset);
      final before = axis.axisScale!.domain;
      zoom.moveToSelection(
        view.context,
        coord,
        fw.Rect.fromCenter(center: plot.center, width: plot.width / 10, height: plot.height / 10),
      );
      await tester.pumpAndSettle();
      expect(axis.splitLineMap.keys.map((t) => t.value), contains(48));
      expect(axis.axisScale!.domain, same(before));
      zoom.reset();
      await tester.pumpAndSettle();
      expect(axis.splitLineMap.keys.map((t) => t.value), [0, 20, 40, 60, 80, 100]);
    });
  }

  for (final transposed in [false, true]) {
    testWidgets('缩放事件重绘实际坐标轴的刻度和标签，转置=$transposed', (tester) async {
      final view = await _pump(tester, Cartesian(transposed: transposed), [_points()]);
      final axis = view.axisViewList.singleWhere((axis) => axis.encoder.dim.isX);
      final viewport = axis.axisViewPort;
      final full = axis.splitLineMap.keys.map((t) => t.value).toList();
      expect(full, [0, 20, 40, 60, 80, 100]);
      viewport.setMaxZoom(10);
      viewport.zoomToRange(transposed ? NormalizedRange.of(0.5, 0.6) : NormalizedRange.of(0.4, 0.5));
      await tester.pumpAndSettle();
      expect(axis.splitLineMap.keys.map((t) => t.label), ['40', '42', '44', '46', '48', '50']);
      viewport.scrollByView(viewport.viewSize / 10);
      await tester.pumpAndSettle();
      expect(axis.splitLineMap.keys.map((t) => t.value), transposed ? [40, 42, 44, 46, 48] : [42, 44, 46, 48, 50]);
      viewport.reset();
      await tester.pumpAndSettle();
      expect(axis.splitLineMap.keys.map((t) => t.value), full);
      expect(tester.takeException(), isNull);
    });
  }
}

PointMark<int> _points() => PointMark<int>(
  dataProvider: ConstDataProvider([0, 50, 100]),
  animation: AnimationSpec.none,
  encoders: [
    Encoder.of(dim: Dim.x, fieldName: 'x', accessor: (n, _) => n),
    Encoder.of(dim: Dim.y, fieldName: 'y', accessor: (n, _) => n),
  ],
);

Future<CoordView> _pump(
  WidgetTester tester,
  Coord coord,
  List<Mark> marks, {
  List<Interaction> interactions = const [],
}) async {
  final controller = ChartController();
  addTearDown(controller.dispose);
  final option = ChartOption(coord: [coord], marks: marks, interactions: interactions);
  await tester.pumpWidget(
    fw.Directionality(
      textDirection: fw.TextDirection.ltr,
      child: Chart(option, controller: controller),
    ),
  );
  await tester.pumpAndSettle();
  return controller.context!.viewManager.coordView!;
}

final class _MidpointTicks implements TickMethod {
  @override
  List<num> ticks(num start, num stop, [int? count, TickOption? options]) => [start, (start + stop) / 2, stop];
}
