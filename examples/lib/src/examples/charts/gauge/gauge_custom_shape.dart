import 'package:flutter/painting.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

const _maximum = 425.0;

final gaugeCustomShapeExample = ExampleItem(
  '仪表盘自定义指针形状',
  'assets/previews/charts/gauge/gauge_custom_shape.png',
  sourceCode: exampleSources['charts/gauge/gauge_custom_shape.dart']!,
  option: gaugeOption(
    referenceSize: const Size(1280, 960),
    center: const Offset(640, 480),
    radius: 388,
    // 得分四舍五入显示，指针和占比使用原始精度
    value: _maximum * 0.375,
    maximum: _maximum,
    ticks: const GaugeTicks(
      startOffset: 19,
      length: 8,
      width: 2,
      labelOffset: 53,
      tickColor: Color(0xFF1D2129),
      labelStyle: TextStyle(color: Color(0xFF1D2129), fontFamily: 'NotoSansSC', fontSize: 24),
    ),
    track: (canvas, arc, value, maximum) => drawGaugeProgress(
      canvas,
      arc,
      value,
      maximum,
      width: 34,
      color: const Color(0xF230BF78),
      background: const Color(0xF2D1D1D1),
    ),
    pointer: _drawTriangle,
    readout: (canvas, value, maximum, scale) =>
        drawScoreAndPercent(canvas, value, maximum, y: 90, fontSize: 40, scale: scale, percentDigits: 1),
  ),
);

void _drawTriangle(Canvas canvas) {
  final path = Path()
    ..moveTo(0, -16)
    ..lineTo(201, 0)
    ..lineTo(0, 16)
    ..close();
  canvas.drawPath(path, Paint()..color = gaugeGreen);
}
