import 'package:flutter/widgets.dart';
import 'package:graviz_op/graviz_op.dart';

void main() {
  // 按原顺序调整纵坐标，相邻标签的中心至少相隔 32 像素
  const points = [
    PavaPoint(target: 32, lowerBound: 16, upperBound: 200),
    PavaPoint(target: 70, lowerBound: 16, upperBound: 200),
    PavaPoint(target: 76, lowerBound: 16, upperBound: 200),
    PavaPoint(target: 85, lowerBound: 16, upperBound: 200),
    PavaPoint(target: 172, lowerBound: 16, upperBound: 200),
  ];
  final centers = const PavaSolver().solve(points, minGap: 32);
  final comparison = Row(
    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
    children: [
      _labels('原始位置', points.map((point) => point.target).toList()),
      _labels('避让后', centers),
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
              child: SizedBox(width: 400, height: 260, child: comparison),
            ),
          ),
        ),
      ),
    ),
  );
}

Widget _labels(String title, List<num> centers) {
  const labels = ['微博', '论坛', '网站', '微信', '客户端'];
  return Column(
    children: [
      Text(
        title,
        style: const TextStyle(fontSize: 18, color: Color(0xFF192F4B)),
      ),
      SizedBox(
        width: 150,
        height: 216,
        child: Stack(
          children: [
            for (final (index, y) in centers.indexed)
              Positioned(
                top: y.toDouble() - 13,
                width: 150,
                height: 26,
                child: ColoredBox(
                  color: index.isEven
                      ? const Color(0xFF2263CB)
                      : const Color(0xFF007D80),
                  child: Center(
                    child: Text(
                      labels[index],
                      style: const TextStyle(
                        color: Color(0xFFFFFFFF),
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ],
  );
}
