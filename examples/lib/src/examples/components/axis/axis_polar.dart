import 'dart:math' as math;

import 'package:flutter/widgets.dart' hide Align;
import 'package:graviz/graviz.dart' hide Stack;

import '../../../model/base.dart';
import '../../source_code.g.dart';

final axisPolarExample = ExampleItem.of(
  '极坐标下坐标轴',
  'assets/previews/components/axis/axis_polar.png',
  sourceCode: exampleSources['components/axis/axis_polar.dart']!,
  builder: (context) => LayoutBuilder(
    builder: (context, constraints) {
      final diameter = math.min(constraints.maxWidth, constraints.maxHeight);
      return Stack(
        children: [
          Positioned.fill(child: Chart(_chart)),
          Positioned(
            left: 0,
            right: 0,
            top: (constraints.maxHeight - diameter) / 2 + diameter * .11,
            child: IgnorePointer(
              child: Text(
                _title.name,
                textAlign: TextAlign.center,
                style: _title.labelStyle.textStyle,
              ),
            ),
          ),
        ],
      );
    },
  ),
);

final _chart = ChartOption(
  legend: const Legend(show: false),
  animation: AnimationSpec.none,
  coord: [_DashedPolar()],
  marks: [
    // 透明锚点为角度轴和半径轴提供比例尺。
    PointMark<(int, int)>(
      dataProvider: ConstDataProvider(const [(5, 5), (10, 10)]),
      expectedCoordType: CoordType.polar,
      encoders: [
        Encoder.of(dim: Dim.x, accessor: (point, _) => point.$1, scale: _scale),
        Encoder.of(dim: Dim.y, accessor: (point, _) => point.$2, scale: _scale),
        Encoder.valueOf(dim: Dim.style, value: const Color(0x00000000)),
      ],
    ),
  ],
  interactions: const [],
);

const _scale = ScaleSpec(domains: [5, 10], interval: 1, nice: false, start0: false);
const _grid = PaintStyle.stroke(strokeColor: Color(0x30ff7479), strokeWidth: 9);
const _title = AxisTitle('AxisY', labelStyle: LabelStyle(textStyle: TextStyle(fontSize: 13)));

// 半径轴沿用 Graviz 的刻度和排版，用虚线路径绘制圆形网格。
class _DashedPolar extends Polar {
  _DashedPolar({super.id})
    : super(
        outerRadius: const Num.percent(.86),
        axisStyles: const [
          AxisSpec.ofX(
            tick: null,
            label: AxisLabel(
              layout: AngleLabelLayout.tangent,
              formatter: _angleLabel,
              showMinLabel: false,
              showMaxLabel: false,
            ),
          ),
          AxisSpec.ofY(
            tick: null,
            title: _title,
            label: AxisLabel(
              style: LabelStyle(textStyle: TextStyle(fontSize: 14, color: Color(0xff858585))),
            ),
            splitLine: SplitLine(dash: [3, 4], s1: _grid, s2: _grid),
          ),
        ],
      );

  @override
  Coord copyWith({required String id}) => _DashedPolar(id: id);

  @override
  PolarCoordView asCoordView(Context context) => _DashedPolarView(context, this);
}

String _angleLabel(Object? value) {
  final tick = value as num;
  return tick > 5 && tick < 10 ? '${tick.round()}' : '';
}

class _DashedPolarView extends PolarCoordView {
  _DashedPolarView(super.context, super.coord);

  @override
  AxisView onBuildAxisView(ScaleBinding binding) => visualAxisOfBinding(binding) == AxisDim.radius
      ? _DashedRadiusAxis(context, this, binding)
      : super.onBuildAxisView(binding);
}

class _DashedRadiusAxis extends RadiusAxisView<PolarCoordView> {
  _DashedRadiusAxis(super.context, super.coord, super.scaleBinding);

  @override
  AxisSplitLineShape onBuildSplitLine(
    SplitLine splitLine,
    Scale scale,
    NormalizedRange range,
    AxisTickInfo tickInfo,
  ) {
    final tick = tickInfo.tick;
    final radius = coord.radius.atT(tick.pos);
    final circle = Path()..addOval(Rect.fromCircle(center: center, radius: radius));
    return PathAxisShape(value: tick, shapePath: circle.dashPath(splitLine.dash), useStroke: true);
  }

  @override
  Text2? onBuildAxisTitle(Scale scale, NormalizedRange range) => null;
}
