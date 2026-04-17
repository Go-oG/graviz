import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

final sliderWheelExample = ExampleItem(
  '滚轮缩放',
  'assets/previews/components/slider/slider_wheel.gif',
  sourceCode: exampleSources['components/slider/slider_wheel.dart']!,
  option: _chart(),
);

ChartOption _chart() {
  final data = AssetDataProvider(
    asset: 'assets/data/alipay/551d80c6-a6be-4f3c-a82a-abd739e12977.csv',
  );
  return ChartOption(
    padding: const EdgeInsets.fromLTRB(12, 8, 18, 10),
    animation: AnimationSpec.none,
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(
            tick: null,
            label: AxisLabel(formatter: _dateTick, interval: 0),
            splitLine: SplitLine(dash: [2, 3], styleFun: _dateGrid),
          ),
          AxisSpec.ofY(splitLine: SplitLine(dash: [2, 3])),
        ],
        sliders: [
          SliderSpec.x(
            initValue: const [0, 1],
            trackSize: const Num.fixed(16),
            viewSize: const Num.fixed(25),
            padding: const Num.fixed(4),
            track: _PriceTrack(data),
            selection: const DefaultSliderSelection(
              selectionStyle: PaintStyle.fill(fillColor: Color(0x382885f5)),
            ),
            handle: const _DateHandle(),
          ),
        ],
      ),
    ],
    marks: [
      LineMark<Map<String, Object?>>(
        dataProvider: data,
        encoders: [
          Encoder.of(
            dim: Dim.x,
            fieldName: 'date',
            accessor: (row, _) => DateTime.parse(row['date'].toString()),
            scale: const ScaleSpec(timeUnit: TimeUnit.day),
          ),
          yField('close', scale: const ScaleSpec(domains: [0, 700], interval: 100, nice: false)),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(strokeColor: Color(0xff6488b0), strokeWidth: 1.1),
          ),
        ],
      ),
    ],
    interactions: [
      SliderWheel(wheelSensitivity: .08, minRange: .02, y: SliderWheelDirection.never),
      _FitPriceRange(data),
      TooltipInteraction(shared: true, crosshairsX: true),
    ],
  );
}

String _dateTick(Object? value) {
  if (value is! DateTime || value.day != 1) return '';

  return value.month == 1 ? '${value.year}' : '';
}

class _PriceTrack extends DefaultSliderTrack {
  _PriceTrack(this.data) : super(trackStyle: const PaintStyle.fill(fillColor: Color(0xfff2f4f6)));

  final AssetDataProvider data;
  List<double>? _overview;

  @override
  void draw(Canvas2 canvas, SliderBuildContext context) {
    super.draw(canvas, context);
    if (data.isEmpty) return;
    final values = _overview ??= [
      for (var index = 0; index < data.length; index += 8) (data[index]['close'] as num).toDouble(),
    ];
    final min = values.reduce(math.min);
    final span = math.max(1, values.reduce(math.max) - min);
    final rect = context.trackRect;
    final path = Path();
    for (final (index, value) in values.indexed) {
      final x = rect.left + rect.width * index / (values.length - 1);
      final y = rect.bottom - 2 - (rect.height - 4) * (value - min) / span;
      if (index == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xff80cbb0)
        ..style = PaintingStyle.stroke,
    );
  }
}

class _DateHandle implements SliderHandle {
  const _DateHandle();

  @override
  double get handleSize => 18;

  @override
  void draw(Canvas2 canvas, SliderBuildContext context, SliderPart part) {
    final start = part == SliderPart.startHandle;
    final rect = context.rectOf(part);

    final edge = RRect.fromRectAndRadius(
      Rect.fromCenter(center: rect.center, width: 10, height: 19),
      const Radius.circular(2),
    );
    canvas.drawRRect(edge, Paint()..color = const Color(0xfffafafa));
    canvas.drawRRect(
      edge,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = const Color(0xffbec6ce),
    );
    for (final dx in const [-1.5, 1.5]) {
      final center = rect.center.translate(dx, 0);
      canvas.drawLine(
        center.translate(0, -5),
        center.translate(0, 5),
        Paint()..color = const Color(0xffa8b3bd),
      );
    }

    final range = context.state.range;
    final fraction = start ? range.start.value : range.end.value;
    final first = DateTime(2007, 4, 23);
    final last = DateTime(2012, 5, 1);
    final date = first.add(Duration(days: (last.difference(first).inDays * fraction).round()));
    final text = TextPainter(
      text: TextSpan(
        text: '${date.year}/${date.month}/${date.day}',
        style: const TextStyle(color: Color(0xff596674), fontSize: 10),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final track = context.trackRect;
    final left = rect.left - 1 - text.width;
    final right = rect.right + 1;
    final drawLeft = start ? left >= track.left : right + text.width > track.right;
    text.paint(canvas.canvas, Offset(drawLeft ? left : right, rect.center.dy - text.height / 2));
    text.dispose();
  }
}

PaintStyle _dateGrid(ScaleData tick) => _dateTick(tick.value).isEmpty
    ? PaintStyle.empty
    : const PaintStyle.stroke(strokeColor: Color(0xffeeeeee));

// 横轴缩放或拖动结束后，纵轴显示可见交易日的价格范围。
class _FitPriceRange extends Interaction {
  _FitPriceRange(this.data) : super(events: const []);

  final AssetDataProvider data;

  @override
  void onInit(Context context) {
    super.onInit(context);
    var registered = false;
    addDispose(
      context.listenerEvent<LifecycleEvent>((event) {
        if (registered || event.type != LifecycleType.afterRender || data.isEmpty) return;
        final coord = context.viewManager.coordView;
        if (coord == null) return;
        registered = true;

        final first = DateTime.parse(data[0]['date'].toString());
        final last = DateTime.parse(data[data.length - 1]['date'].toString());
        final period = last.difference(first).inDays;
        final prices = [
          for (final row in data.value)
            (
              at: DateTime.parse(row['date'].toString()).difference(first).inDays / period,
              close: (row['close'] as num).toDouble(),
            ),
        ];
        var previous = NormalizedRange.full;
        addDispose(
          coord.viewport.listen((event) {
            if (!event.hasX) return;
            final range = coord.xViewPort.dataRange;
            if (range == previous) return;
            previous = range;
            final values = prices
                .where((price) => price.at >= range.start.value && price.at <= range.end.value)
                .map((price) => price.close);
            if (values.isEmpty) return;
            final low = values.reduce(math.min);
            final high = values.reduce(math.max);
            final padding = math.max(4, (high - low) * .08);
            const upperLimit = 700;
            final target = range == NormalizedRange.full
                ? NormalizedRange.full
                : NormalizedRange.of(
                    1 - (high + padding).clamp(0, upperLimit) / upperLimit,
                    1 - (low - padding).clamp(0, upperLimit) / upperLimit,
                  );
            dispatchAction(
              CoordZoomToRangeAction(
                coord: coord.coord,
                direction: AxisDim.y,
                range: target,
                expandMaxZoom: true,
              ),
            );
          }, Priority.low),
        );
      }),
    );
  }
}
