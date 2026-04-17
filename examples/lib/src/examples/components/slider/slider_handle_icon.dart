import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

final sliderHandleIconExample = ExampleItem(
  '自定义手柄图标',
  'assets/previews/components/slider/slider_handle_icon.png',
  sourceCode: exampleSources['components/slider/slider_handle_icon.dart']!,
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
            title: AxisTitle("date", align: Align.center),
            label: AxisLabel(formatter: _dateTick, interval: 0),
            splitLine: SplitLine(dash: [2, 3], styleFun: _dateGrid),
          ),
          AxisSpec.ofY(
            title: AxisTitle.ofY("close"),
            splitLine: SplitLine(dash: [2, 3]),
          ),
        ],
        sliders: [
          SliderSpec.x(
            minHitSize: const Num.fixed(28),
            initValue: const [.3, .7],
            trackSize: const Num.fixed(13),
            viewSize: const Num.fixed(25),
            padding: const Num.fixed(4),
            track: _PriceTrack(data),
            selection: const DefaultSliderSelection(
              selectionStyle: PaintStyle(
                fillGradient: LinearGradient(colors: [Color(0x19667eea), Color(0x19f5576c)]),
                strokeColor: Color(0xff667eea),
                strokeWidth: 1.5,
              ),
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
          yField('close', scale: const ScaleSpec(domains: [50, 350], nice: false, interval: 50)),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(strokeColor: Color(0xff667eea), strokeWidth: 1.7),
          ),
        ],
      ),
    ],
    interactions: [TooltipInteraction(shared: true, crosshairsX: true)],
  );
}

String _dateTick(Object? value) {
  if (value is! DateTime || value.day != 1) return '';

  if (value.month == 1) return '${value.year}';
  return const {4: 'April', 7: 'July', 10: 'October'}[value.month] ?? '';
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

    final path = Path()
      ..moveTo(rect.center.dx, rect.center.dy - 8)
      ..lineTo(rect.center.dx + 6, rect.center.dy)
      ..lineTo(rect.center.dx, rect.center.dy + 8)
      ..lineTo(rect.center.dx - 6, rect.center.dy)
      ..close();
    final colors = start
        ? const [Color(0xff667eea), Color(0xff764ba2)]
        : const [Color(0xfff093fb), Color(0xfff5576c)];
    canvas.drawPath(path, Paint()..shader = LinearGradient(colors: colors).createShader(rect));
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = const Color(0xffffffff),
    );
    canvas.drawCircle(rect.center, 1.7, Paint()..color = const Color(0xffffffff));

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
