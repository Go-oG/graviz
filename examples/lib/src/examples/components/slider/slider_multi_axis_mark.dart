import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final sliderMultiAxisMarkExample = ExampleItem(
  'Mark层级自适应',
  'assets/previews/components/slider/slider_multi_axis_mark.gif',
  sourceCode: exampleSources['components/slider/slider_multi_axis_mark.dart']!,
  option: _chart(),
);

ChartOption _chart() {
  final random = math.Random(83);
  final points = [
    for (var day = 0; day < 60; day++)
      <String, Object?>{
        'date': 'Day-${day + 1}',
        'sales': math.sin(day / 10) * 300 + 800 + random.nextDouble() * 200,
        'profit': math.cos(day / 8) * 50 + 75 + random.nextDouble() * 25,
        'revenue': math.sin(day / 12) * 800 + 1500 + random.nextDouble() * 300,
      },
  ];
  final data = ConstDataProvider(points);
  final days = points.map((point) => point['date']!).toList();
  final position = ScaleSpec(type: ScaleType.band, domains: days, innerPadding: 0);
  final profit = LineMark<Map<String, Object?>>(
    dataProvider: data,
    encoders: [
      xField('date', scale: position),
      yField('profit', scaleId: 'profit', independent: true),
      styleValue(const PaintStyle.stroke(strokeColor: Color(0xfff14f54), strokeWidth: 2)),
    ],
  );
  final marks = <Mark>[
    IntervalMark<Map<String, Object?>>(
      dataProvider: data,
      encoders: [
        xField('date', scale: position),
        yField('sales'),
        styleValue(const Color(0xa61890ff)),
      ],
    ),
    profit,
    AreaMark<Map<String, Object?>>(
      dataProvider: data,
      encoders: [
        xField('date', scale: position),
        yField('revenue', scaleId: 'revenue', independent: true),
        styleValue(const Color(0x6652c41a)),
      ],
    ),
  ];
  return ChartOption(
    padding: const EdgeInsets.fromLTRB(10, 14, 14, 8),
    animation: AnimationSpec.none,
    legend: Legend.none,
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(
            title: AxisTitle('date', align: Align.center),
            label: AxisLabel(
              rotate: Angle.degrees(90),
              padding: 3,
              interval: 0,
              style: LabelStyle(textStyle: TextStyle(fontSize: 9, color: Color(0xff666666))),
            ),
          ),
          AxisSpec.ofY(
            title: AxisTitle.ofY('sales'),
            splitLine: SplitLine(dash: [2, 3]),
          ),
          AxisSpec.ofY(scaleId: 'profit', align: Align.start, title: AxisTitle.ofY('profit')),
          AxisSpec.ofY(scaleId: 'revenue', align: Align.start, title: AxisTitle.ofY('revenue')),
        ],
        sliders: [
          SliderSpec.x(
            minHitSize: const Num.fixed(28),
            initValue: const [0, 1],
            minRangeRatio: .04,
            trackSize: const Num.fixed(12),
            handle: _DayHandle(days),
          ),
        ],
      ),
    ],
    marks: marks,
    interactions: [
      // 只调整共享日期轴的这三个图层，分别计算销量、利润和收入的可见范围。
      ViewportAutoFitInteraction(marks: marks, filterOutside: true),
      TooltipInteraction(shared: true, crosshair: Crosshair.x),
    ],
  );
}

class _DayHandle extends DefaultSliderHandle {
  const _DayHandle(this.days)
    : super(
        handleSize: 10,
        handleStyle: const PaintStyle(fillColor: Color(0xfffafafa), strokeColor: Color(0xffbec6ce)),
      );

  final List<Object> days;

  @override
  void draw(Canvas2 canvas, SliderBuildContext context, SliderPart part) {
    super.draw(canvas, context, part);
    final start = part == SliderPart.startHandle;
    final rect = context.rectOf(part);
    final range = context.state.range;
    final fraction = start ? range.start.value : range.end.value;
    final day = days[(fraction * (days.length - 1)).round()];
    final text = TextPainter(
      text: TextSpan(
        text: '$day',
        style: const TextStyle(fontSize: 9, color: Color(0xff778692)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(
      canvas.canvas,
      Offset(start ? rect.right + 4 : rect.left - text.width - 4, rect.center.dy - text.height / 2),
    );
    text.dispose();
  }
}
