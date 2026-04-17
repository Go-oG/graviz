import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final appleActivityExample = ExampleItem(
  "Apple 活动图",
  'assets/previews/charts/radial/apple_activity.png',
  sourceCode: exampleSources['charts/radial/apple_activity.dart']!,
  option: _build(),
);

enum _Arrow { up, right, doubleRight }

typedef _Activity = ({String name, double progress, Color color, _Arrow arrow, double arrowPosition});

const _activities = <_Activity>[
  (name: '站立', progress: 0.8, color: Color(0xFF24CEDA), arrow: _Arrow.up, arrowPosition: 0.047),
  (name: '锻炼', progress: 0.267, color: Color(0xFFA3FB19), arrow: _Arrow.doubleRight, arrowPosition: 0.029),
  (name: '活动', progress: 0.217, color: Color(0xFFEC2040), arrow: _Arrow.right, arrowPosition: 0.021),
];
const _progressScale = ScaleSpec(domains: [0, 1], nice: false);
const _ringScale = ScaleSpec(innerPadding: 0.12, outerPadding: 0.06);

ChartOption _build() {
  final data = ConstDataProvider(_activities);
  final ring = Encoder<_Activity>.of(dim: Dim.y, accessor: (e, _) => e.name, scale: _ringScale);
  return ChartOption(
    marks: [
      IntervalMark<_Activity>(
        encoders: [
          Encoder.valueOf(dim: Dim.x, value: 1, scale: _progressScale),
          ring,
          Encoder.of(dim: Dim.style, accessor: (e, _) => e.color.withValues(alpha: 0.25)),
        ],
        dataProvider: data,
      ),
      IntervalMark<_Activity>(
        clip: false,
        corner: Corner.all(60),
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (e, _) => e.progress, fieldName: '完成率', scale: _progressScale),
          ring,
          Encoder.of(
            dim: Dim.style,
            accessor: (e, _) => PaintStyle.fill(
              fillColor: e.color,
              shadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 13, offset: Offset(1, -4))],
            ),
          ),
        ],
        dataProvider: data,
      ),
      PointMark<_Activity>(
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (e, _) => e.arrowPosition, scale: _progressScale),
          ring,
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(
              strokeColor: radialTextColor,
              strokeWidth: 2.8,
              strokeCap: StrokeCap.round,
              strokeJoin: StrokeJoin.round,
            ),
          ),
        ],
        shapeBuilder: (_, _, desc) => _arrowShape(desc),
        dataProvider: data,
      ),
    ],
    coord: [
      Polar(innerRadius: const Num.percent(0.2), outerRadius: const Num.percent(0.853), axisStyles: hiddenRadialAxes),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
  );
}

Shape? _arrowShape(ShapeDesc desc) {
  final activity = desc.datum?.origin;
  if (activity is! _Activity) return null;
  final center = desc.boundary.boxCenter;
  final arrow = activity.arrow;
  final doubleRight = arrow == _Arrow.doubleRight;
  Offset point(double x, double y) => center + (arrow == _Arrow.up ? Offset(y, -x) : Offset(x, y));
  final tip = point(doubleRight ? 3 : 8, 0);
  final headBase = doubleRight ? -4.0 : 1.0;
  final path = Path()
    ..moveTo2(point(-9, 0))
    ..lineTo2(tip)
    ..moveTo2(point(headBase, -8))
    ..lineTo2(tip)
    ..lineTo2(point(headBase, 8));
  if (doubleRight) {
    path
      ..moveTo2(point(2, -8))
      ..lineTo2(point(9, 0))
      ..lineTo2(point(2, 8));
  }
  return PathShape(path, false);
}
