import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final polarBoxplotExample = ExampleItem(
  '径向箱线图',
  'assets/previews/charts/box/polar_boxplot.png',
  sourceCode: exampleSources['charts/box/polar_boxplot.dart']!,
  option: _polarBoxplot(),
);

ChartOption _polarBoxplot() {
  return ChartOption(
    marks: [
      PointMark<Map<String, Object?>>(
        dataProvider: ConstDataProvider(shared.regionBoxData),
        encoders: [
          ...shared.boxPositions(categoryScale: shared.regionScale, valueScale: shared.regionValues),
          shared.boxColorEncoder('x', shared.regionColors),
        ],
        shapeBuilder: _polarBox,
      ),
    ],
    title: const ChartTitle(show: true, text: 'y', textStyle: shared.boxTitle, padding: EdgeInsets.zero, margin: EdgeInsets.only(top: 24)),
    coord: [
      Polar(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
        innerRadius: const Num.percent(0.2),
        outerRadius: const Num.percent(0.9),
        axisStyles: const [
          AxisSpec.ofX(
            label: AxisLabel(inside: false, padding: 0, style: shared.boxLabel),
            tick: shared.boxTick,
          ),
          AxisSpec.ofY(
            label: AxisLabel(inside: true, padding: 3, style: shared.boxLabel),
            tick: null,
            splitLine: shared.boxGrid,
          ),
        ],
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
    toolTip: const Tooltip(confine: true),
  );
}

Shape? _polarBox(MarkView view, ShapeSpec _, ShapeDesc desc) {
  final coord = view.coord;
  final datum = desc.datum;
  if (coord is! BasicPolarView || datum == null) return null;
  final layout = BoxHelper.compute(datum: datum, boxType: BoxType.boxplot);
  if (layout == null) return null;

  final start = coord.angleAt(layout.xList.first);
  final end = coord.angleAt(layout.xList.last);
  final middle = (start + end) / 2;
  final center = coord.coordCenter;
  final radii = layout.yList.map(coord.radius.atT).toList();
  final box = Arc(center: center, innerRadius: radii[1], outRadius: radii[3], startAngle: start, sweepAngle: end - start).path;

  final stroke = Path()..addPath(box, Offset.zero);
  for (final index in [0, 2, 4]) {
    stroke.addArc(Rect.fromCircle(center: center, radius: radii[index]), start.radians, (end - start).radians);
  }
  for (final (from, to) in [(0, 1), (3, 4)]) {
    stroke
      ..moveTo2(CoordUtil.circlePoint(radii[from], middle, center: center))
      ..lineTo2(CoordUtil.circlePoint(radii[to], middle, center: center));
  }
  return LinearBoxShape(strokePath: stroke, fillPath: box);
}
