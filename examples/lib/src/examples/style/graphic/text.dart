import 'dart:math' as math;

import 'package:flutter/widgets.dart' hide Align;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

const _unit = ScaleSpec(domains: [0, 1], nice: false);
final Encoder<double> _x = Encoder.valueOf(dim: Dim.x, value: 0.5, scale: _unit);
final Encoder<double> _y = Encoder.valueOf(dim: Dim.y, value: 0.5, scale: _unit);

final _chart = ChartOption(
  animation: AnimationSpec.none,
  coord: [
    Cartesian(axisStyles: const [AxisSpec.ofX(enable: false), AxisSpec.ofY(enable: false)]),
  ],
  marks: [
    PointMark<double>(
      dataProvider: ConstDataProvider(const [0.0]),
      encoders: [
        _x,
        _y,
        Encoder.valueOf(dim: Dim.width, value: 308),
        Encoder.valueOf(dim: Dim.height, value: 308),
        Encoder.valueOf(
          dim: Dim.style,
          value: const PaintStyle.stroke(strokeColor: Color(0xff1677ff), strokeWidth: 2),
        ),
      ],
    ),
    PointMark<double>(
      dataProvider: ConstDataProvider(const [0.581]),
      encoders: [
        _x,
        _y,
        Encoder.valueOf(dim: Dim.width, value: 291),
        Encoder.valueOf(dim: Dim.height, value: 291),
        Encoder.valueOf(dim: Dim.style, value: const Color(0xff218af8)),
        Encoder.of(
          dim: Dim.shape,
          accessor: (percent, _) => LiquidShapeSpec(
            percent: percent,
            waveCount: 2,
            waves: const [
              LiquidWave(amplitude: 0.025, length: 0.17),
              LiquidWave(
                amplitude: 0.025,
                length: 0.17,
                phase: math.pi,
                opacity: 0.48,
                direction: -1,
              ),
            ],
          ),
        ),
      ],
    ),
    TextMark.of(
      x: const Num.percent(0.5),
      y: const Num.percent(0.5),
      text: 'center text',
      align: Alignment.center,
      style: const LabelStyle(
        textStyle: TextStyle(
          color: Color(0xffffffff),
          fontSize: 28,
          fontWeight: FontWeight.w600,
          fontFamily: 'NotoSansSC',
          shadows: [Shadow(color: Color(0xffa6d7ff), blurRadius: 5, offset: Offset(1, 3))],
        ),
      ),
    ),
  ],
  interactions: const [],
);

final textExample = ExampleItem.of(
  '配置文字的样式',
  'assets/previews/style/graphic/text.png',
  sourceCode: exampleSources['style/graphic/text.dart']!,
  builder: (_) => SizedBox.expand(
    child: FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(width: 1088, height: 340, child: Chart(_chart)),
    ),
  ),
);
