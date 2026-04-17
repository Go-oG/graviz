import 'dart:math' as math;

import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';

const _tolerance = 0.01;

void main() {
  for (final mode in SpiderLabelMode.values) {
    testWidgets('$mode 保持配置的折线形状，不随宽视图拉长', (tester) async {
      final layout = SpiderLabelLayout(
        mode: mode,
        radialLength: 17,
        railPadding: 3,
        maxRoutingWidth: 42,
        horizontalLength: 13,
        labelGap: 7,
      );
      final view = await _pumpPie(tester, layout);
      final wide = _checkLayout(view, layout);
      expect(wide, hasLength(12));

      tester.view.physicalSize = const fw.Size(800, 400);
      await tester.pumpAndSettle();
      final narrower = _checkLayout(view, layout);
      for (var i = 0; i < wide.length; i++) {
        expect((wide[i] - narrower[i]).distance, lessThan(_tolerance));
      }
    });
  }

  testWidgets('径向延伸通过过渡段避让密集标签', (tester) async {
    const layout = SpiderLabelLayout(
      mode: SpiderLabelMode.radialExtension,
      minSpacing: 6,
      maxRoutingWidth: 56,
      maxTurnAngle: 30,
    );
    final view = await _pumpPie(
      tester,
      layout,
      startAngle: const Angle.degrees(-10),
      sweepAngle: const Angle.degrees(20),
      count: 6,
    );
    final elements = _sectors(view).toList()..sort((a, b) => _anchor(a).dy.compareTo(_anchor(b).dy));
    expect(elements, hasLength(6));
    fw.Rect? previous;
    var shifted = false;
    for (final element in elements) {
      final label = element.labels.single;
      expect(label.show, true);
      final bounds = label.labelBounds;
      if (previous != null) expect(bounds.top - previous.bottom, greaterThanOrEqualTo(layout.minSpacing - _tolerance));
      previous = bounds;

      final line = label.labelLinePath!.computeMetrics().single;
      final radial = line.getTangentForOffset(layout.radialLength)!.position;
      final bend = line.getTangentForOffset(line.length - layout.horizontalLength)!.position;
      final slope = (bend.dy - radial.dy).abs() / (bend.dx - radial.dx).abs();
      expect(slope, lessThanOrEqualTo(math.tan(layout.maxTurnAngle * math.pi / 180) + _tolerance));
      shifted |= (bend.dy - radial.dy).abs() > _tolerance;
    }
    expect(shifted, true);
  });

  testWidgets('固定列布线在饼图顶部密集时朝同一方向过渡', (tester) async {
    const layout = SpiderLabelLayout(
      mode: SpiderLabelMode.routedColumn,
      radialLength: 24,
      maxRoutingWidth: 12,
      maxTurnAngle: 85,
    );
    final view = await _pumpPie(
      tester,
      layout,
      width: 891,
      height: 606,
      padding: const fw.EdgeInsets.symmetric(horizontal: 92, vertical: 16),
      outerRadius: const Num.percent(0.8),
      style: const LabelStyle(textStyle: fw.TextStyle(fontSize: 16, height: 1.15)),
      values: const [93.33, 6.67, 4.77, 1.44, 1.12, 1.05, 0.81, 0.39, 0.37, 0.17],
    );
    expect(_checkLayout(view, layout), hasLength(10));

    final left =
        _sectors(view).where((element) => _anchor(element).dx < (element.boundary as PolarBoundary).center.dx).toList()
          ..sort((a, b) => _anchor(a).dy.compareTo(_anchor(b).dy));
    expect(left, hasLength(9));
    fw.Rect? previous;
    var largestShift = 0.0;
    for (final element in left) {
      final sector = element.boundary as PolarBoundary;
      final bounds = element.labels.single.labelBounds;
      final radialY =
          sector.center.dy + (_anchor(element).dy - sector.center.dy) * (1 + layout.radialLength / sector.or);
      final shift = bounds.center.dy - radialY;
      expect(shift, greaterThanOrEqualTo(-_tolerance));
      largestShift = math.max(largestShift, shift);
      if (previous != null) {
        expect(bounds.right, closeTo(previous.right, _tolerance));
        expect(bounds.top - previous.bottom, greaterThanOrEqualTo(layout.minSpacing - _tolerance));
      }
      previous = bounds;
    }
    expect(largestShift, greaterThan(layout.maxRoutingWidth));
    expect(
      largestShift,
      lessThanOrEqualTo(layout.maxRoutingWidth * math.tan(layout.maxTurnAngle * math.pi / 180) + _tolerance),
    );
  });

  testWidgets('较窄视图缩短布线宽度并保留水平线段与标签间距', (tester) async {
    const layout = SpiderLabelLayout(
      mode: SpiderLabelMode.fixedColumn,
      maxRoutingWidth: 200,
      horizontalLength: 14,
      labelGap: 8,
    );
    final view = await _pumpPie(tester, layout, width: 520);
    final coord = view.coord as BasicPolarView;
    final bounds = coord.selfBox.shift(coord.coordLocalToViewLocal(fw.Offset.zero));
    for (final element in _sectors(view)) {
      final sector = element.boundary as PolarBoundary;
      final label = element.labels.single;
      expect(label.show, true);
      expect(bounds.inflate(_tolerance).contains(label.labelBounds.topLeft), true);
      expect(bounds.inflate(_tolerance).contains(label.labelBounds.bottomRight), true);

      final line = label.labelLinePath!.computeMetrics().single;
      final bend = line.getTangentForOffset(line.length - layout.horizontalLength)!.position;
      final end = line.getTangentForOffset(line.length)!.position;
      final labelEdge = bend.dx > sector.center.dx ? label.labelBounds.left : label.labelBounds.right;
      expect((end.dx - bend.dx).abs(), closeTo(layout.horizontalLength, _tolerance));
      expect((labelEdge - end.dx).abs(), closeTo(layout.labelGap, _tolerance));
      expect((bend.dx - sector.center.dx).abs(), lessThan(sector.or + layout.maxRoutingWidth));
    }
  });
}

List<fw.Offset> _checkLayout(MarkView view, SpiderLabelLayout layout) {
  final elements = _sectors(view);
  final bends = <fw.Offset>[];
  final ellipseHeights = <bool, double>{};
  for (final element in elements) {
    final sector = element.boundary as PolarBoundary;
    final center = sector.center;
    final label = element.labels.single;
    final line = label.labelLinePath!.computeMetrics().single;
    final anchor = line.getTangentForOffset(0)!.position;
    final bend = line.getTangentForOffset(line.length - layout.horizontalLength)!.position;
    final end = line.getTangentForOffset(line.length)!.position;
    final isRight = anchor.dx > center.dx;
    final labelEdge = isRight ? label.labelBounds.left : label.labelBounds.right;
    expect((anchor - _anchor(element)).distance, lessThan(_tolerance));
    expect(end.dy, closeTo(bend.dy, _tolerance));
    expect(label.labelBounds.center.dy, closeTo(bend.dy, _tolerance));
    expect((end.dx - bend.dx).abs(), closeTo(layout.horizontalLength, _tolerance));
    expect((labelEdge - end.dx).abs(), closeTo(layout.labelGap, _tolerance));

    final relative = bend - center;
    final railRadius = sector.or + layout.radialLength + layout.railPadding;
    final bendRadius = railRadius + layout.maxRoutingWidth;
    expect(relative.dx.abs(), lessThanOrEqualTo(bendRadius + _tolerance));
    if (layout.mode == SpiderLabelMode.ellipse) {
      final t = relative.dx / bendRadius;
      final height = relative.dy.abs() / math.sqrt(1 - t * t);
      expect(height, closeTo(ellipseHeights.putIfAbsent(isRight, () => height), _tolerance));
    } else {
      expect(relative.dx.abs(), closeTo(bendRadius, _tolerance));
    }

    var transitionStart = anchor;
    var lengthBeforeTransition = 0.0;
    if (layout.mode == SpiderLabelMode.radialExtension || layout.mode == SpiderLabelMode.routedColumn) {
      lengthBeforeTransition = layout.radialLength;
      transitionStart = center + (anchor - center) * (1 + layout.radialLength / sector.or);
      expect(
        (line.getTangentForOffset(lengthBeforeTransition)!.position - transitionStart).distance,
        lessThan(_tolerance),
      );
    }
    if (layout.mode == SpiderLabelMode.routedColumn) {
      final rail = fw.Offset(center.dx + (isRight ? railRadius : -railRadius), transitionStart.dy);
      lengthBeforeTransition += (rail - transitionStart).distance;
      expect((line.getTangentForOffset(lengthBeforeTransition)!.position - rail).distance, lessThan(_tolerance));
      transitionStart = rail;
    }
    expect(
      line.length,
      closeTo(lengthBeforeTransition + (bend - transitionStart).distance + layout.horizontalLength, _tolerance),
    );
    bends.add(relative);
  }
  if (layout.mode == SpiderLabelMode.ellipse) {
    expect(bends.map((bend) => bend.dx.abs().round()).toSet().length, greaterThan(1));
  }
  return bends;
}

fw.Offset _anchor(LeafElement element) {
  final sector = element.boundary as PolarBoundary;
  return CoordUtil.circlePoint(sector.or, (sector.startAngle + sector.endAngle) / 2, center: sector.center);
}

List<LeafElement> _sectors(MarkView view) =>
    view.getAllElements().whereType<LeafElement>().toList()..sort((a, b) => a.datum.index.compareTo(b.datum.index));

Future<MarkView> _pumpPie(
  WidgetTester tester,
  SpiderLabelLayout layout, {
  double width = 1200,
  double height = 400,
  fw.EdgeInsets padding = const fw.EdgeInsets.all(16),
  Num outerRadius = const Num.percent(0.75),
  LabelStyle style = const LabelStyle(textStyle: fw.TextStyle(fontSize: 10)),
  Angle startAngle = const Angle.degrees(-90),
  Angle sweepAngle = Angle.full,
  int count = 12,
  List<double>? values,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = fw.Size(width, height);
  final controller = ChartController();
  final mark = IntervalMark<int>(
    dataProvider: ConstDataProvider(List.generate(values?.length ?? count, (index) => index)),
    encoders: [
      Encoder.of(dim: Dim.y, accessor: (index, _) => values?[index] ?? 1, scale: const ScaleSpec(nice: false)),
    ],
    transforms: const [StackMarkTransform(groupBy: [])],
    label: DataLabel(
      text: (element) {
        final index = (element as LeafElement).datum.index;
        return LabelData([LabelItem(index.isEven ? 'Label $index' : '$index')]);
      },
      position: (_) => LabelPosition.outside,
      style: (_) => style,
      labelLine: const PaintStyle.stroke(),
      ignoreViewportClip: true,
      transform: layout,
    ),
  );
  final option = ChartOption(
    marks: [mark],
    coord: [
      Theta(
        startAngle: startAngle,
        sweepAngle: sweepAngle,
        padding: padding,
        outerRadius: outerRadius,
        axisStyles: const [AxisSpec.ofX(enable: false), AxisSpec.ofY(enable: false)],
      ),
    ],
    interactions: const [],
  );
  addTearDown(() async {
    await tester.pumpWidget(const fw.SizedBox.shrink());
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    controller.dispose();
  });
  await tester.pumpWidget(
    fw.Directionality(
      textDirection: fw.TextDirection.ltr,
      child: fw.SizedBox.expand(child: Chart(option, controller: controller)),
    ),
  );
  await tester.pumpAndSettle();
  return controller.context!.viewManager.markViewMap[mark]!;
}
