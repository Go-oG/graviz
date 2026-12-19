import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_svg/graviz_svg.dart';

void main() {
  const scores = [
    {'name': 'Jan', 'value': 26},
    {'name': 'Feb', 'value': 40},
    {'name': 'Mar', 'value': 30},
    {'name': 'Apr', 'value': 24},
    {'name': 'May', 'value': 15},
  ];
  final data = ConstDataProvider(scores);
  final diamond = SvgShapeSpec.str(
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
    '<path d="M12 1 L23 12 L12 23 L1 12 Z" fill="#1967d2"/>'
    '<circle cx="12" cy="12" r="4" fill="white"/>'
    '</svg>',
  );

  // 折线和 SVG 标记使用相同的横纵坐标
  final option = ChartOption(
    marks: [
      LineMark(
        lineStyle: MonotoneXCurve(smooth: 0.5),
        dataProvider: data,
        encoders: [
          xField('name'),
          yField('value', scale: ScaleSpec(domains: [0, 50])),
          opacityValue(0.5),
        ],
      ),
      PointMark(
        dataProvider: data,
        encoders: [
          xField('name'),
          yField('value'),
          shapeValue(diamond),
          ...sizeValue(28),
        ],
      ),
    ],
    interactions: Interactions.tooltip(),
  );

  runApp(
    WidgetsApp(
      color: const Color(0xFFFFFFFF),
      debugShowCheckedModeBanner: false,
      builder: (_, _) => ColoredBox(
        color: const Color(0xFFFFFFFF),
        child: SafeArea(
          child: Center(
            child: SizedBox(width: 720, height: 400, child: Chart(option)),
          ),
        ),
      ),
    ),
  );
}
