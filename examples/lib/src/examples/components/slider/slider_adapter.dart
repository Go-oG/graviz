import 'dart:math' as math;

import 'package:flutter/widgets.dart' hide Align, Animation;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final sliderAdapterExample = ExampleItem.of(
  '自适应过滤',
  'assets/previews/components/slider/slider_adapter.gif',
  sourceCode: exampleSources['components/slider/slider_adapter.dart']!,
  builder: (context) => FutureBuilder<ChartOption>(
    future: _option,
    builder: (context, snapshot) {
      if (snapshot.hasError) return Center(child: Text('${snapshot.error}'));
      final option = snapshot.data;
      return option == null ? const SizedBox.expand() : Chart(option);
    },
  ),
);

final _option = _chart();

Future<ChartOption> _chart() async {
  final random = math.Random(197);
  const mean = 398.1071705535;
  final threshold = math.exp(-mean);
  final samples = List.generate(5000, (_) {
    var product = 1.0;
    var value = -1;
    do {
      product *= random.nextDouble();
      value++;
    } while (product >= threshold);
    return <String, Object?>{'sample': value};
  });
  final bins = await const HistogramBinTransform(field: 'sample', binWidth: 5).transform(samples);
  bins.removeWhere((bin) {
    final edges = bin['x'] as List<num>;
    return edges.last <= 325 || edges.first >= 475;
  });
  final data = ConstDataProvider(bins);
  return ChartOption(
    animation: AnimationSpec.none,
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(tick: null, splitLine: SplitLine(dash: [2, 3])),
          AxisSpec.ofY(
            title: AxisTitle.ofY('count'),
            splitLine: SplitLine(dash: [2, 3]),
          ),
        ],
        sliders: const [
          SliderSpec.x(
            minHitSize: Num.fixed(28),
            initValue: [0, 1],
            minRangeRatio: .035,
            trackSize: Num.fixed(14),
            handle: _BinHandle(),
          ),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        dataProvider: data,
        encoders: [
          xField('x', scale: const ScaleSpec(domains: [325, 475], start0: false, nice: false)),
          yField('count', scale: const ScaleSpec(splitCount: 6)),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle(
              fillColor: Color(0xff2688f8),
              strokeColor: Color(0xffffffff),
              strokeWidth: 1,
            ),
          ),
        ],
      ),
    ],
    interactions: [_AdaptCounts(data, bins), TooltipInteraction(shared: false)],
  );
}

class _AdaptCounts extends Interaction {
  _AdaptCounts(this.data, this.bins) : super(events: const []);

  final ConstDataProvider<Map<String, Object?>> data;
  final List<Map<String, Object?>> bins;

  @override
  void onInit(Context context) {
    super.onInit(context);
    if (data.isNotEmpty && data.length != bins.length) data.setData(bins);
    addDispose(
      context.listenerEvent<SliderFilterEvent>((event) {
        if (event.initValue || event.range == NormalizedRange.full && data.length == bins.length) {
          return;
        }
        final first = 325 + 150 * event.range.start.value;
        final last = 325 + 150 * event.range.end.value;
        // 保留完整横轴定义域，仅用选区相交的箱重新推断纵轴。
        data.setData(
          bins.where((bin) {
            final edges = bin['x'] as List<num>;
            return edges.last > first && edges.first < last;
          }),
        );
      }),
    );
  }
}

class _BinHandle extends DefaultSliderHandle {
  const _BinHandle()
    : super(
        handleSize: 10,
        handleStyle: const PaintStyle(fillColor: Color(0xfffafafa), strokeColor: Color(0xffbec6ce)),
      );

  @override
  void draw(Canvas2 canvas, SliderBuildContext context, SliderPart part) {
    super.draw(canvas, context, part);
    final start = part == SliderPart.startHandle;
    final rect = context.rectOf(part);
    final range = context.state.range;
    final value = 325 + 150 * (start ? range.start.value : range.end.value);
    final text = TextPainter(
      text: TextSpan(
        text: value.toStringAsFixed(0),
        style: const TextStyle(fontSize: 10, color: Color(0xff778692)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(
      canvas.canvas,
      Offset(start ? rect.right + 5 : rect.left - text.width - 5, rect.center.dy - text.height / 2),
    );
    text.dispose();
  }
}
