import 'dart:math' as math;

import 'package:flutter/services.dart' show rootBundle;
import 'package:graviz/graviz.dart' as g show Align;
import 'package:graviz/graviz.dart' hide Align;
import 'package:material_ui/material_ui.dart' hide DataRow, Tooltip;

import '../../../model/base.dart';
import '../../source_code.g.dart';

final binSizeExample = ExampleItem(
  '大小分箱',
  'assets/previews/analysis/bin/bin_size.png',
  sourceCode: exampleSources['analysis/bin/bin_size.dart']!,
  builder: (_) => const _SizeBinView(),
  option: _fullChart,
);

const _maxCount = 167.0;
const _imdbRating = 'IMDB Rating';
const _rottenTomatoesRating = 'Rotten Tomatoes Rating';
const _blue = Color(0xFF3589FF);
const _titleStyle = TextStyle(color: Color(0xFF292F39), fontFamily: 'NotoSansSC', fontSize: 12);
const _tickStyle = TextStyle(color: Color(0xFF979A9F), fontFamily: 'NotoSansSC', fontSize: 12);
const _axisLabel = AxisLabel(style: LabelStyle(textStyle: _tickStyle), padding: 4);
const _axisTick = AxisTick(
  inside: false,
  tick: MainTick(length: 4, style: PaintStyle.stroke(strokeColor: Color(0xFFAAAEB2))),
);
const _gridStroke = PaintStyle.stroke(strokeColor: Color(0xFFF0F1F3));
const _grid = SplitLine(dash: [3, 4], s1: _gridStroke, s2: _gridStroke);
const _fullRange = RangeValues(1, _maxCount);
const _sizeScale = ScaleSpec(
  type: ScaleType.power,
  base: 0.5,
  domains: [0, _maxCount],
  ranges: [0, 20],
);
final _movies = ConstDataProvider<Map<String, Object?>>(
  const [],
  transform: [
    CustomTransform(
      (_) async => JsonDataProvider(
        await rootBundle.loadString('assets/data/antv/movies.json'),
      ).onBuildDataTable(),
    ),
  ],
);
final _fullChart = _binSize(_fullRange);

ChartOption _binSize(RangeValues range) {
  return ChartOption(
    padding: const EdgeInsets.fromLTRB(30, 12, 29, 34),
    coord: [
      Cartesian(
        padding: EdgeInsets.zero,
        axisStyles: const [
          AxisSpec.ofX(
            title: AxisTitle(
              _imdbRating,
              align: g.Align.center,
              nameGap: 8,
              labelStyle: LabelStyle(textStyle: _titleStyle),
            ),
            label: _axisLabel,
            tick: _axisTick,
            splitLine: _grid,
          ),
          AxisSpec.ofY(
            title: AxisTitle.ofY(
              _rottenTomatoesRating,
              nameGap: 12,
              labelStyle: LabelStyle(textStyle: _titleStyle),
            ),
            label: _axisLabel,
            tick: _axisTick,
            splitLine: _grid,
          ),
        ],
      ),
    ],
    marks: [
      PointMark<Map<String, Object?>>(
        encoders: [
          xField(
            _imdbRating,
            scale: const ScaleSpec(domains: [1, 10], interval: 2, nice: false, start0: false),
          ),
          yField(
            _rottenTomatoesRating,
            scale: const ScaleSpec(domains: [0, 110], interval: 20, nice: false),
          ),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.fill(fillColor: _blue),
          ),
          for (final dim in [Dim.width, Dim.height])
            Encoder.valueOf(dim: dim, fieldName: 'count', value: 1, scale: _sizeScale),
        ],
        dataProvider: _movies,
        transforms: [
          BinTransform(
            thresholdsX: 10,
            thresholdsY: 10,
            groupBy: [],
            reducers: {Dim.width: Reducers.count, Dim.height: Reducers.count},
          ),
          MapMarkTransform((bin) {
            // 圆点放在两个分箱边界的中点。
            bin[Dim.x] = (bin.getNumber(Dim.x)! + bin.getNumber(Dim.x1)!) / 2;
            bin[Dim.y] = (bin.getNumber(Dim.y)! + bin.getNumber(Dim.y1)!) / 2;
            bin.remove(Dim.x1);
            bin.remove(Dim.y1);
            return bin;
          }),
          if (range != _fullRange)
            FilterMarkTransform((row) {
              final count = row.getNumber(Dim.width);
              return count != null && count >= range.start && count <= range.end;
            }),
        ],
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
  );
}

class _SizeBinView extends StatefulWidget {
  const _SizeBinView();

  @override
  State<_SizeBinView> createState() => _SizeBinViewState();
}

class _SizeBinViewState extends State<_SizeBinView> {
  var _range = _fullRange;
  var _option = _fullChart;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(31, 26, 0, 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('count', style: _titleStyle),
                SizedBox(
                  width: 200,
                  height: 30,
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      rangeTrackShape: const _CountTrack(),
                      rangeThumbShape: const _CountThumb(),
                      overlayShape: SliderComponentShape.noOverlay,
                    ),
                    child: RangeSlider(
                      min: _fullRange.start,
                      max: _fullRange.end,
                      values: _range,
                      semanticFormatterCallback: (value) => value.toStringAsFixed(0),
                      onChanged: (values) => setState(() => _range = values),
                      onChangeEnd: (values) {
                        final range = RangeValues(
                          values.start.roundToDouble(),
                          values.end.roundToDouble(),
                        );
                        setState(() {
                          _range = range;
                          _option = range == _fullRange ? _fullChart : _binSize(range);
                        });
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(child: Chart(_option)),
      ],
    );
  }
}

class _CountTrack extends RangeSliderTrackShape {
  const _CountTrack();

  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) => Rect.fromLTWH(offset.dx + 10, offset.dy + 3, math.max(0, parentBox.size.width - 20), 12);

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required Offset startThumbCenter,
    required Offset endThumbCenter,
    bool isEnabled = false,
    bool isDiscrete = false,
    required TextDirection textDirection,
  }) {
    final rect = getPreferredRect(parentBox: parentBox, sliderTheme: sliderTheme, offset: offset);
    final canvas = context.canvas;
    final wedge = Path()..addPolygon([rect.bottomLeft, rect.topRight, rect.bottomRight], true);
    canvas.drawPath(wedge, Paint()..color = const Color(0xFFE8EBEF));
    canvas
      ..save()
      ..clipRect(
        Rect.fromLTRB(
          math.min(startThumbCenter.dx, endThumbCenter.dx),
          rect.top,
          math.max(startThumbCenter.dx, endThumbCenter.dx),
          rect.bottom,
        ),
      )
      ..drawPath(wedge, Paint()..color = _blue)
      ..restore();

    final tickPaint = Paint()..color = const Color(0x770E456D);
    final label = TextPainter(textDirection: textDirection);
    for (final value in [50, 100, 150]) {
      final fraction = (value - _fullRange.start) / (_fullRange.end - _fullRange.start);
      final x = rect.left + rect.width * fraction;
      canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), tickPaint);
      label.text = TextSpan(text: '$value', style: _tickStyle);
      label.layout();
      label.paint(canvas, Offset(x - label.width / 2, rect.bottom + 2));
    }
    label.dispose();
  }
}

class _CountThumb extends RangeSliderThumbShape {
  const _CountThumb();

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(7, 16);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    bool isDiscrete = false,
    bool isEnabled = false,
    bool isOnTop = false,
    TextDirection textDirection = TextDirection.ltr,
    required SliderThemeData sliderTheme,
    Thumb thumb = Thumb.start,
    bool isPressed = false,
  }) {
    final canvas = context.canvas;
    final shape = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: 7, height: 16),
      const Radius.circular(2),
    );
    final outline = Paint()
      ..color = const Color(0xFFB7B9BC)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    canvas.drawRRect(shape, Paint()..color = const Color(0xFFFDFDFD));
    canvas.drawRRect(shape, outline);
    for (final x in [-1.0, 1.0]) {
      canvas.drawLine(center + Offset(x, -4), center + Offset(x, 4), outline);
    }
  }
}
