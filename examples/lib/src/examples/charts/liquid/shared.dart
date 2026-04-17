import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:graviz/graviz.dart';

ChartOption buildLiquidChart({
  required double percent,
  Color fillColor = const Color(0xff1677ff),
  Color? backgroundColor,
  Path? clipPath,
  String? contentText,
  TextStyle? contentStyle,
}) {
  final marks = <Mark>[
    _liquidMark(
      percent: percent,
      fillColor: fillColor,
      backgroundColor: backgroundColor,
      clipPath: clipPath,
    ),
    if (contentText != null)
      TextMark.of(
        x: Num.percent(0.5),
        y: Num.percent(0.5),
        text: contentText,
        align: Alignment.center,
        style: LabelStyle(
          textStyle: contentStyle ?? const TextStyle(color: Colors.black, fontSize: 24),
          maxLines: 1,
          direction: AxisDir.horizontal,
        ),
      ),
  ];

  return ChartOption(
    marks: marks,
    coord: [
      Cartesian(axisStyles: const [AxisSpec.ofX(enable: false), AxisSpec.ofY(enable: false)]),
    ],
    interactions: const [],
  );
}

PointMark<Map<String, Object>> _liquidMark({
  required double percent,
  required Color fillColor,
  Color? backgroundColor,
  Path? clipPath,
}) {
  return PointMark<Map<String, Object>>(
    encoders: [
      Encoder.valueOf(
        dim: Dim.x,
        value: 0.5,
        scale: const ScaleSpec(domains: [0, 1], nice: false),
      ),
      Encoder.valueOf(
        dim: Dim.y,
        value: 0.5,
        scale: const ScaleSpec(domains: [0, 1], nice: false),
      ),
      Encoder.valueOf(dim: Dim.width, value: 220),
      Encoder.valueOf(dim: Dim.height, value: 220),
      Encoder.valueOf(
        dim: Dim.style,
        value: PaintStyle.fill(fillColor: fillColor),
      ),
      Encoder.valueOf(
        dim: Dim.shape,
        value: LiquidShapeSpec(
          percent: percent,
          clipPath: clipPath,
          backgroundColor: backgroundColor,
          outlineStyle: const PaintStyle.stroke(strokeColor: Color(0xff1677ff), strokeWidth: 4),
          padding: const EdgeInsets.all(8),
          waves: const [
            LiquidWave(length: 0.58, speed: 1),
            LiquidWave(length: 0.42, speed: -0.65, phase: math.pi, opacity: 0.45),
          ],
        ),
      ),
    ],
    dataProvider: ConstDataProvider(const [
      {'x': 0.5, 'y': 0.5},
    ]),
  );
}

class LiquidChart extends StatefulWidget {
  final ChartOption Function() optionBuilder;

  const LiquidChart({super.key, required this.optionBuilder});

  @override
  State<LiquidChart> createState() => _LiquidChartState();
}

class _LiquidChartState extends State<LiquidChart> {
  late ChartOption option;

  @override
  void initState() {
    super.initState();
    option = widget.optionBuilder();
  }

  @override
  void didUpdateWidget(covariant LiquidChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.optionBuilder != widget.optionBuilder) {
      option = widget.optionBuilder();
    }
  }

  @override
  Widget build(BuildContext context) => Chart(option);
}
