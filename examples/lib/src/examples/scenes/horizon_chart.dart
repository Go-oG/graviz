import 'dart:math' as math;

import '../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Animation, Curve, Element;
import 'package:flutter/services.dart';
import 'package:graviz/graviz.dart' hide Align;

import '../source_code.g.dart';

const _trafficAsset = 'assets/data/scene/horizon_chart/traffic.csv';
const _rowHeight = 25.0;
const _marginTop = 30.0;
const _padding = 1.0;
const _schemes = <String, Map<int, List<Color>>>{
  'Blues': Palette.schemeBlues,
  'Greens': Palette.schemeGreens,
  'Greys': Palette.schemeGreys,
  'Oranges': Palette.schemeOranges,
  'Purples': Palette.schemePurples,
  'Reds': Palette.schemeReds,
  'BuGn': Palette.schemeBuGn,
  'BuPu': Palette.schemeBuPu,
  'GnBu': Palette.schemeGnBu,
  'OrRd': Palette.schemeOrRd,
  'PuBu': Palette.schemePuBu,
  'PuBuGn': Palette.schemePuBuGn,
  'PuRd': Palette.schemePuRd,
  'RdPu': Palette.schemeRdPu,
  'YlGn': Palette.schemeYlGn,
  'YlGnBu': Palette.schemeYlGnBu,
  'YlOrBr': Palette.schemeYlOrBr,
  'YlOrRd': Palette.schemeYlOrRd,
};

// 迁移自 Mike Bostock 的 https://observablehq.com/@d3/horizon-chart/2
final horizonChartExample = ExampleItem.of(
  '地平线图',
  'assets/previews/scenes/horizon_chart.png',
  sourceCode: exampleSources['scenes/horizon_chart.dart']!,
  builder: (_) => const _HorizonChart(),
);

class _TrafficPoint {
  final int time;
  final double value;

  _TrafficPoint(this.time, this.value);
}

class _TrafficSeries {
  final String name;
  final List<_TrafficPoint> points;

  _TrafficSeries(this.name, this.points);
}

class _TrafficData {
  final List<_TrafficSeries> series;
  final int start;
  final int end;
  final double maxValue;

  _TrafficData(this.series, this.start, this.end, this.maxValue);
}

Future<_TrafficData> _loadTraffic() async {
  final source = CSVDataProvider(await rootBundle.loadString(_trafficAsset));
  try {
    await source.init();
    final groups = <String, List<_TrafficPoint>>{};
    for (final row in source.value) {
      final date = row['date'] as DateTime;
      // CSV 会将纯日期解析为本地时间，按原有年月日还原 UTC，保留午夜记录的位置
      final time = date.isUtc
          ? date
          : DateTime.utc(
              date.year,
              date.month,
              date.day,
              date.hour,
              date.minute,
              date.second,
              date.millisecond,
            );
      groups
          .putIfAbsent('${row['name']}', () => [])
          .add(
            _TrafficPoint(
              time.millisecondsSinceEpoch,
              double.tryParse('${row['value']}') ?? double.nan,
            ),
          );
    }
    final series = [
      for (final entry in groups.entries)
        _TrafficSeries(entry.key, entry.value..sort((a, b) => a.time.compareTo(b.time))),
    ];
    final points = series.expand((series) => series.points).toList();
    return _TrafficData(
      series,
      points.map((point) => point.time).reduce(math.min),
      points.map((point) => point.time).reduce(math.max),
      points.map((point) => point.value).where((value) => value.isFinite).reduce(math.max),
    );
  } finally {
    source.dispose();
  }
}

class _HorizonChart extends StatefulWidget {
  const _HorizonChart();

  @override
  State<_HorizonChart> createState() => _HorizonChartState();
}

class _HorizonChartState extends State<_HorizonChart> {
  late Future<_TrafficData> _data = _loadTraffic();
  final _scroll = ScrollController();
  String _scheme = 'Blues';
  int _bands = 7;
  ChartOption? _option;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Wrap(
            spacing: 16,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('配色'),
                  const SizedBox(width: 8),
                  DropdownButton<String>(
                    value: _scheme,
                    items: [
                      for (final name in _schemes.keys)
                        DropdownMenuItem(value: name, child: Text(name)),
                    ],
                    onChanged: (scheme) {
                      if (scheme == null || scheme == _scheme) return;
                      setState(() {
                        _scheme = scheme;
                        _option = null;
                      });
                    },
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('色带 $_bands'),
                  SizedBox(
                    width: 180,
                    child: Slider(
                      min: 1,
                      max: 9,
                      divisions: 8,
                      value: _bands.toDouble(),
                      label: '$_bands',
                      onChanged: (value) {
                        final bands = value.round();
                        if (bands == _bands) return;
                        setState(() {
                          _bands = bands;
                          _option = null;
                        });
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<_TrafficData>(
            future: _data,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: TextButton(
                    onPressed: () => setState(() => _data = _loadTraffic()),
                    child: const Text('交通数据加载失败，点击重试'),
                  ),
                );
              }
              final data = snapshot.data;
              if (data == null) return const Center(child: CircularProgressIndicator());
              final colors = _schemes[_scheme]![math.max(3, _bands)]!
                  .skip(math.max(0, 3 - _bands))
                  .toList();
              _option ??= ChartOption(
                marks: [
                  PointMark<_TrafficSeries>(
                    dataProvider: ConstDataProvider(data.series, idGetter: (series) => series.name),
                    encoders: const [],
                    layoutTransform: _HorizonLayout(data, colors),
                    animation: AnimationSpec.none,
                  ),
                ],
                coord: [CustomCoord()],
                legend: const Legend(show: false),
                toolTip: null,
                interactions: const [],
                gestureConfig: const GestureConfig(enableScroll: false, enableZoom: false),
              );
              return LayoutBuilder(
                builder: (context, constraints) => Scrollbar(
                  controller: _scroll,
                  thumbVisibility: true,
                  child: SingleChildScrollView(
                    controller: _scroll,
                    child: SizedBox(
                      width: constraints.maxWidth,
                      height: _marginTop + data.series.length * _rowHeight,
                      child: Chart(_option!, key: ValueKey((_scheme, _bands))),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _HorizonLayout extends StaticMarkLayout {
  final _TrafficData data;
  final List<Color> colors;

  const _HorizonLayout(this.data, this.colors);

  @override
  void layout(CoreMarkView view, List<MarkElement> elementList) {
    var index = 0;
    for (final element in elementList.whereType<LeafElement>()) {
      final series = element.datum.origin as _TrafficSeries;
      final path = Path();
      double? firstX;
      double? lastX;
      void closeSegment() {
        if (firstX == null) return;
        path
          ..lineTo(lastX!, _rowHeight)
          ..lineTo(firstX!, _rowHeight)
          ..close();
        firstX = lastX = null;
      }

      for (final point in series.points) {
        if (!point.value.isFinite) {
          closeSegment();
          continue;
        }
        final x = (point.time - data.start) / (data.end - data.start) * view.width;
        final y =
            _rowHeight - point.value / data.maxValue * colors.length * (_rowHeight - _padding);
        if (firstX == null) {
          firstX = x;
          path.moveTo(x, _rowHeight);
        }
        path.lineTo(x, y);
        lastX = x;
      }
      closeSegment();
      element.attr = _HorizonAttr(
        _HorizonShape(series.name, path, index++, view.width, colors, data),
      );
    }
  }
}

class _HorizonAttr extends LayoutAttr {
  final _HorizonShape shape;

  _HorizonAttr(this.shape);

  @override
  Shape toShape(
    MarkView view,
    MarkElement element,
    ShapeSpec type,
    LineStyle lineStyle,
    List<double> dash,
  ) => shape;
}

class _HorizonShape extends Shape with ShapeMixin {
  final String name;
  final Path area;
  final int index;
  final double width;
  final List<Color> colors;
  final _TrafficData data;
  late final TextPainter _label = _text(name);
  late final List<(double, TextPainter)> _ticks = _makeTicks();

  _HorizonShape(this.name, this.area, this.index, this.width, this.colors, this.data);

  double get top => _marginTop + index * _rowHeight;

  TextPainter _text(String text) => TextPainter(
    text: TextSpan(
      text: text,
      style: const TextStyle(fontFamily: 'NotoSansSC', fontSize: 10, color: Colors.black),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  List<(double, TextPainter)> _makeTicks() {
    if (index != 0) return const [];
    final ticks = d3Time(
      DateTime.fromMillisecondsSinceEpoch(data.start, isUtc: true),
      DateTime.fromMillisecondsSinceEpoch(data.end, isUtc: true),
      math.max(1, (width / 80).round()),
      null,
      true,
    );
    final labels = <(double, TextPainter)>[];
    for (final date in ticks) {
      final x = (date.millisecondsSinceEpoch - data.start) / (data.end - data.start) * width;
      if (x < 10 || x >= width - 10) continue;
      final label = date.hour == 0
          ? formatDate(date, 'EEE DD')
          : '${date.hour % 12 == 0 ? 12 : date.hour % 12} ${date.hour < 12 ? 'AM' : 'PM'}';
      labels.add((x, _text(label)));
    }
    return labels;
  }

  @override
  Boundary onBoundary() =>
      RectBoundary.fromRect(Rect.fromLTRB(0, index == 0 ? 0 : top, width, top + _rowHeight));

  @override
  Path getPath() => Path()..addRect(boundary.asRect);

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) => false;

  @override
  List<Curve> onBuildSegments() => const [];

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, double animateT) {
    if (index == 0) {
      final paint = Paint()
        ..color = Colors.black
        ..strokeWidth = 1;
      for (final (x, label) in _ticks) {
        canvas.drawLine(Offset(x, _marginTop), Offset(x, _marginTop - 6), paint);
        label.paint(canvas.canvas, Offset(x - label.width / 2, _marginTop - 9 - label.height));
      }
    }
    canvas.save();
    canvas.translate(0, top);
    canvas.clipRect(Rect.fromLTWH(0, _padding, width, _rowHeight - _padding), doAntiAlias: false);
    final fill = Paint()..style = PaintingStyle.fill;
    // 将同一面积路径逐层向下平移并裁剪，较高数值由更深的颜色覆盖
    for (var band = 0; band < colors.length; band++) {
      canvas.save();
      canvas.translate(0, band * _rowHeight);
      canvas.drawPath(area, fill..color = colors[band]);
      canvas.restore();
    }
    canvas.restore();
    _label.paint(canvas.canvas, Offset(4, top + (_rowHeight + _padding - _label.height) / 2));
  }

  @override
  void dispose() {
    _label.dispose();
    for (final (_, label) in _ticks) {
      label.dispose();
    }
    super.dispose();
  }
}
