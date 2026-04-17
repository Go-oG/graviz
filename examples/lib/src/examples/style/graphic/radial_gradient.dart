import 'package:flutter/painting.dart';
import 'package:flutter/widgets.dart' show Matrix4;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final radialGradientExample = ExampleItem(
  '配置环形渐变',
  'assets/previews/style/graphic/radial_gradient.png',
  sourceCode: exampleSources['style/graphic/radial_gradient.dart']!,
  option: ChartOption(
    padding: const EdgeInsets.fromLTRB(34, 14, 26, 14),
    legend: const Legend(show: false),
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(
            title: AxisTitle('genre', align: Align.center, labelStyle: _axisTitle),
            label: AxisLabel(style: _axisLabel),
            tick: null,
          ),
          AxisSpec.ofY(
            title: AxisTitle.ofY('sold', labelStyle: _axisTitle),
            label: AxisLabel(style: _axisLabel),
            splitLine: SplitLine(dash: [3, 4]),
            tick: null,
          ),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        animation: AnimationSpec.none,
        dataProvider: ConstDataProvider(const [
          {'genre': 'Sports', 'sold': 30},
          {'genre': 'Strategy', 'sold': 115},
          {'genre': 'Action', 'sold': 120},
          {'genre': 'Shooter', 'sold': 350},
          {'genre': 'Other', 'sold': 150},
        ]),
        encoders: [
          xField('genre'),
          yField('sold', scale: const ScaleSpec(domains: [0, 350], nice: false, splitCount: 7)),
          Encoder.valueOf(dim: Dim.style, value: _barStyle),
        ],
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction()],
  ),
);

const _axisLabel = LabelStyle(
  textStyle: TextStyle(color: Color(0xff90969b), fontSize: 14, fontFamily: 'NotoSansSC'),
);

const _barStyle = PaintStyle.fill(
  fillGradient: RadialGradient(
    radius: 0.53,
    colors: [Color(0xfff6fcff), Color(0xff94cbf7), Color(0xff2695ff)],
    stops: [0.02, 0.43, 1],
    transform: _FitToBar(),
  ),
);

/// 按柱子的长边确定半径，使柱内的高光保持圆形。
class _FitToBar extends GradientTransform {
  const _FitToBar();

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    final side = bounds.shortestSide;
    if (side <= 0) return Matrix4.identity();
    final scale = bounds.longestSide / side;
    final center = bounds.center;
    return Matrix4.diagonal3Values(scale, scale, 1)
      ..setTranslationRaw(center.dx * (1 - scale), center.dy * (1 - scale), 0);
  }
}

const _axisTitle = LabelStyle(
  textStyle: TextStyle(color: Color(0xff303030), fontSize: 13, fontFamily: 'NotoSansSC'),
);
