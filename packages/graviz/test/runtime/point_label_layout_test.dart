import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';

const _layout = PointLabelLayout();
const _style = LabelStyle(textStyle: fw.TextStyle(fontSize: 10), rotate: Angle.degrees(15));

void main() {
  testWidgets('重合散点的标签沿多个方向避让，稀疏标签保持原位', (tester) async {
    final mark = _pointMark(const [(0.5, 0.5, 'A'), (0.5, 0.5, 'B'), (0.5, 0.5, 'C'), (0.8, 0.25, 'D')]);
    final view = await _pumpChart(tester, mark);
    final elements = _points(view);
    expect(elements, hasLength(4));

    final placed = <fw.Rect>[];
    for (final element in elements) {
      final label = element.labels.single;
      expect(label.show, true);
      expect(label.labelStyle.rotate, _style.rotate);
      final otherPoints = elements.where((point) => !identical(point, element) || label.labelLinePath != null);
      expect(otherPoints.any((point) => point.boundary.asRect.overlaps(label.labelBounds)), false);
      expect(placed.any(label.labelBounds.inflate(_layout.labelGap - 0.001).overlaps), false);
      placed.add(label.labelBounds);
    }

    final cluster = elements.take(3).toList();
    final anchor = cluster.first.boundary.boxCenter;
    expect(cluster.map((element) => element.labels.single.labelBounds.center.dx).toSet().length, greaterThan(1));
    expect(cluster.where((element) => element.labels.single.labelLinePath != null).length, greaterThanOrEqualTo(2));
    for (final element in cluster) {
      final label = element.labels.single;
      final line = label.labelLinePath?.computeMetrics().single;
      if (line == null) continue;
      final start = line.getTangentForOffset(0)!.position;
      final end = line.getTangentForOffset(line.length)!.position;
      expect((start - anchor).distance, lessThan((end - anchor).distance));
      expect(label.labelBounds.inflate(0.001).contains(end), true);
    }

    final isolated = elements.last;
    expect(isolated.labels.single.offset, isolated.shape.labelPosition(LabelPosition.top).position);
    expect(isolated.labels.single.labelLinePath, isNull);
  });

  testWidgets('靠边的标签向内避让，无法放入绘图区的标签被隐藏', (tester) async {
    final mark = _pointMark(const [
      (0, 0.5, 'Edge'),
      (0.65, 0.5, 'A label too wide to fit within the viewport at any candidate position'),
    ]);
    final view = await _pumpChart(tester, mark);
    final [edge, oversized] = _points(view);
    final label = edge.labels.single;
    final bounds = view.coord.paintBoundary!.asRect;
    expect(edge.boundary.boxCenter.dx, closeTo(bounds.left, 0.001));
    expect(label.show, true);
    expect(label.labelBounds.left, greaterThanOrEqualTo(bounds.left));
    expect(label.labelLinePath, isNotNull);
    expect(oversized.labels.single.show, false);
    expect(oversized.labels.single.labelLinePath, isNull);
  });

  testWidgets('未生成文字的散点仍参与避让', (tester) async {
    final mark = _pointMark(const [(0.5, 0.5, 'A'), (0.5, 0.5, '')], position: LabelPosition.inside);
    final view = await _pumpChart(tester, mark);
    final [labelled, unlabelled] = _points(view);
    expect(unlabelled.labels, isEmpty);
    final label = labelled.labels.single;
    expect(label.show, true);
    expect(label.labelBounds.overlaps(unlabelled.boundary.asRect), false);
    expect(label.labelLinePath, isNotNull);
  });
}

PointMark<(double, double, String)> _pointMark(
  List<(double, double, String)> rows, {
  LabelPosition position = LabelPosition.top,
}) => PointMark<(double, double, String)>(
  dataProvider: ConstDataProvider(rows),
  encoders: [
    Encoder.of(dim: Dim.x, accessor: (row, _) => row.$1, scale: _unitScale),
    Encoder.of(dim: Dim.y, accessor: (row, _) => row.$2, scale: _unitScale),
  ],
  label: DataLabel(
    position: (_) => position,
    transform: _layout,
    labelLine: const PaintStyle.stroke(strokeColor: fw.Color(0xFF000000)),
    text: (element) {
      final row = (element as LeafElement).datum.origin as (double, double, String);
      return row.$3.isEmpty ? null : LabelData([LabelItem(row.$3, style: _style)]);
    },
  ),
);

const _unitScale = ScaleSpec(type: ScaleType.linear, domains: [0, 1], nice: false);

List<LeafElement> _points(MarkView view) =>
    view.getAllElements().whereType<LeafElement>().toList()..sort((a, b) => a.datum.index.compareTo(b.datum.index));

Future<MarkView> _pumpChart(WidgetTester tester, Mark mark) async {
  final controller = ChartController();
  final option = ChartOption(
    marks: [mark],
    coord: [
      Cartesian(axisStyles: const [AxisSpec.ofX(enable: false), AxisSpec.ofY(enable: false)]),
    ],
    interactions: const [],
  );
  addTearDown(() async {
    await tester.pumpWidget(const fw.SizedBox.shrink());
    controller.dispose();
  });
  await tester.pumpWidget(
    fw.Directionality(
      textDirection: fw.TextDirection.ltr,
      child: fw.Center(
        child: fw.SizedBox(width: 420, height: 280, child: Chart(option, controller: controller)),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller.context!.viewManager.markViewMap[mark]!;
}
