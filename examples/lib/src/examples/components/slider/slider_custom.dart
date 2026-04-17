import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final sliderCustomExample = ExampleItem(
  '自定义样式',
  'assets/previews/components/slider/slider_custom.png',
  sourceCode: exampleSources['components/slider/slider_custom.dart']!,
  option: _chart(),
);

ChartOption _chart() {
  final random = math.Random(16);
  final data = ConstDataProvider([
    for (var x = 0; x < 150; x++)
      {
        'x': x,
        'y': math.sin(x / 15) * 60 + 80 + random.nextDouble() * 25,
        'series': const ['A', 'B', 'C'][x % 3],
      },
  ]);
  return ChartOption(
    animation: AnimationSpec.none,
    legend: const Legend(icon: ShapeSpec.circle, maxWidth: null),
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(
            title: AxisTitle('x', align: Align.center),
            splitLine: SplitLine(dash: [2, 3]),
          ),
          AxisSpec.ofY(
            title: AxisTitle.ofY('y'),
            splitLine: SplitLine(dash: [2, 3]),
          ),
        ],
        sliders: const [
          SliderSpec.x(
            minHitSize: Num.fixed(28),
            initValue: [.1, .8],
            trackSize: Num.fixed(11),
            track: DefaultSliderTrack(trackStyle: PaintStyle.fill(fillColor: Color(0xfff0f0f0))),
            selection: DefaultSliderSelection(
              selectionStyle: PaintStyle.fill(fillColor: Color(0x66ff4d4f)),
            ),
            handle: _BlueHandle(),
          ),
        ],
      ),
    ],
    marks: [
      PointMark<Map<String, Object?>>(
        dataProvider: data,
        expectedStyleType: StyleType.side,
        encoders: [
          xField('x', scale: const ScaleSpec(domains: [0, 149], interval: 20, nice: false)),
          yField('y', scale: const ScaleSpec(domains: [0, 200], interval: 50, nice: false)),
          styleField(
            'series',
            scale: const ScaleSpec(
              ranges: [Color(0xff3285f9), Color(0xff40c5c8), Color(0xfff39159)],
            ),
          ),
          Encoder.valueOf(dim: Dim.width, value: 5),
          Encoder.valueOf(dim: Dim.height, value: 5),
        ],
      ),
    ],
    interactions: [LegendFilter(enableHover: false), TooltipInteraction(shared: false)],
  );
}

class _BlueHandle implements SliderHandle {
  const _BlueHandle();

  @override
  double get handleSize => 16;

  @override
  void draw(Canvas2 canvas, SliderBuildContext context, SliderPart part) {
    final rect = context.rectOf(part);
    final button = Rect.fromCenter(center: rect.center, width: 8, height: 19);
    canvas.drawRRect(
      RRect.fromRectAndRadius(button, const Radius.circular(2)),
      Paint()..color = const Color(0xff1890ff),
    );
    final start = part == SliderPart.startHandle;
    final range = context.state.range;
    final value = (149 * (start ? range.start.value : range.end.value)).round();
    final text = TextPainter(
      text: TextSpan(
        text: 'X: $value',
        style: const TextStyle(fontSize: 10, color: Color(0xff757575)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final left = button.left - 5 - text.width;
    final right = button.right + 5;
    final track = context.trackRect;
    final drawLeft = start ? left >= track.left : right + text.width > track.right;
    text.paint(canvas.canvas, Offset(drawLeft ? left : right, button.center.dy - text.height / 2));
    text.dispose();
  }
}
