import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final sliderMultiAxisViewExample = ExampleItem(
  'View层级自适应',
  'assets/previews/components/slider/slider_multi_axis_view.gif',
  sourceCode: exampleSources['components/slider/slider_multi_axis_view.dart']!,
  option: _chart(),
);

ChartOption _chart() {
  final random = math.Random(74);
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
      Encoder.valueOf(
        dim: Dim.style,
        value: const PaintStyle.stroke(strokeColor: Color(0xfff14f54), strokeWidth: 2),
      ),
    ],
  );
  return ChartOption(
    padding: const EdgeInsets.fromLTRB(10, 14, 14, 8),
    animation: AnimationSpec.none,
    legend: const Legend(show: false),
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
            track: _SalesTrack(points),
          ),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        dataProvider: data,
        encoders: [
          xField('date', scale: position),
          yField('sales'),
          Encoder.valueOf(dim: Dim.style, value: const Color(0xa61890ff)),
        ],
      ),
      profit,
      AreaMark<Map<String, Object?>>(
        dataProvider: data,
        encoders: [
          xField('date', scale: position),
          yField('revenue', scaleId: 'revenue', independent: true),
          Encoder.valueOf(dim: Dim.style, value: const Color(0x6652c41a)),
        ],
      ),
    ],
    interactions: [
      _AdaptViewRange(data, points),
      TooltipInteraction(shared: true, crosshairsX: true),
    ],
  );
}

class _AdaptViewRange extends Interaction {
  _AdaptViewRange(this.data, this.points) : super(events: const []);

  final ConstDataProvider<Map<String, Object?>> data;
  final List<Map<String, Object?>> points;

  @override
  void onInit(Context context) {
    super.onInit(context);
    if (data.isNotEmpty && data.length != points.length) data.setData(points);
    var first = 0;
    var last = points.length;
    addDispose(
      context.listenerEvent<SliderFilterEvent>((event) {
        if (event.initValue) return;
        // 整个视图共享日期选区，各图形按自己的纵轴重新推断范围。

        final start = (event.range.start.value * points.length).floor().clamp(0, points.length - 1);
        final end = (event.range.end.value * points.length).ceil().clamp(start + 1, points.length);
        if (start == first && end == last) return;
        first = start;
        last = end;
        data.setData(points.getRange(first, last));
      }),
    );
  }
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

class _SalesTrack extends DefaultSliderTrack {
  _SalesTrack(this.points);

  final List<Map<String, Object?>> points;

  @override
  void draw(Canvas2 canvas, SliderBuildContext context) {
    super.draw(canvas, context);
    final rect = context.trackRect;
    final path = Path();
    for (final (index, point) in points.indexed) {
      final x = rect.left + rect.width * index / (points.length - 1);
      final y = rect.bottom - rect.height * (point['sales'] as num) / 1500;
      if (index == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xff8fcebb)
        ..style = PaintingStyle.stroke,
    );
  }
}
