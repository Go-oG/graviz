import 'package:flutter/widgets.dart';
import 'package:graviz_scale/graviz_scale.dart';

void main() {
  // 将平行坐标图里的汽车指标映射到同一段像素范围
  const car = {
    'economy (mpg)': 13,
    'cylinders': 8,
    'power (hp)': 175,
    'weight (lb)': 3821,
  };
  final axes = {
    'economy (mpg)': LinearScale(domain: [0, 46.6], range: [0, 300]),
    'cylinders': LinearScale(domain: [3, 8], range: [0, 300]),
    'power (hp)': LinearScale(domain: [0, 230], range: [0, 300]),
    'weight (lb)': LinearScale(domain: [1613, 5140], range: [0, 300]),
  };
  final rows = BandScale<String>(domain: car.keys.toList(), range: [0, 240]);
  const textStyle = TextStyle(color: Color(0xFF192F4B), fontSize: 16);

  final chart = Stack(
    children: [
      for (final (index, metric) in car.keys.indexed)
        Positioned(
          top: rows.bandAt(index).center.value.toDouble() - 20,
          left: 0,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$metric   ${car[metric]}', style: textStyle),
              const SizedBox(height: 6),
              Container(
                width: axes[metric]!.map(car[metric]!)!.toDouble(),
                height: 12,
                color: const Color(0xFF1677FF),
              ),
            ],
          ),
        ),
    ],
  );

  runApp(
    WidgetsApp(
      color: const Color(0xFFFFFFFF),
      debugShowCheckedModeBanner: false,
      builder: (_, _) => ColoredBox(
        color: const Color(0xFFFFFFFF),
        child: SafeArea(
          child: Center(
            child: FittedBox(
              child: SizedBox(width: 320, height: 240, child: chart),
            ),
          ),
        ),
      ),
    ),
  );
}
