import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart' hide Animation, Curve, Element;
import 'package:graviz/graviz.dart' hide Stack;

import '../../model/base.dart';
import '../source_code.g.dart';

const _seriesCount = 20;
const _sampleCount = 964;
const _step = 29;
const _rowStride = _step + 1;
const _marginTop = 30.0;
const _chartHeight = _marginTop + _seriesCount * _rowStride;
const _period = Duration(milliseconds: 250);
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

// 迁移自 D3 的 https://observablehq.com/@d3/realtime-horizon-chart
final realtimeHorizonChartExample = ExampleItem.of(
  '实时地平线图',
  'assets/previews/scenes/realtime_horizon_chart.png',
  sourceCode: exampleSources['scenes/realtime_horizon_chart.dart']!,
  builder: (_) => const _RealtimeHorizonChart(),
);

class _RealtimeHorizonChart extends StatefulWidget {
  const _RealtimeHorizonChart();

  @override
  State<_RealtimeHorizonChart> createState() => _RealtimeHorizonChartState();
}

class _RealtimeHorizonChartState extends State<_RealtimeHorizonChart> {
  final _data = _HorizonBuffer();
  final _cursor = ValueNotifier(0.5);
  final _scroll = ScrollController();
  late final DataProvider<int> _provider;
  late final ChartOption _option;
  Timer? _timer;
  String _scheme = 'Greens';
  int _bands = 7;
  int _version = 0;
  bool _playing = true;

  @override
  void initState() {
    super.initState();
    _data.setColors(_colors);
    _provider = ConstDataProvider([_version], idGetter: (_) => 'horizon');
    _option = ChartOption(
      marks: [
        PointMark<int>(
          dataProvider: _provider,
          encoders: const [],
          layoutTransform: _RealtimeHorizonLayout(_data),
          animation: AnimationSpec.none,
          tileCache: false,
        ),
      ],
      coord: [CustomCoord()],
      legend: const Legend(show: false),
      toolTip: null,
      interactions: const [],
      gestureConfig: const GestureConfig(enableScroll: false, enableZoom: false),
    );
    _startTimer();
  }

  List<Color> get _colors =>
      _schemes[_scheme]![math.max(3, _bands)]!.skip(math.max(0, 3 - _bands)).toList();

  void _refresh() => _provider.setData([++_version]);

  void _startTimer() {
    _timer?.cancel();
    if (!_playing) return;
    _timer = Timer.periodic(_period, (_) {
      _data.advance();
      _refresh();
    });
  }

  void _changeColors() {
    _data.setColors(_colors);
    _refresh();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _provider.dispose();
    _data.dispose();
    _cursor.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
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
                  onChanged: (value) {
                    if (value == null || value == _scheme) return;
                    setState(() => _scheme = value);
                    _changeColors();
                  },
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('色带 $_bands'),
                SizedBox(
                  width: 160,
                  child: Slider(
                    min: 1,
                    max: 9,
                    divisions: 8,
                    value: _bands.toDouble(),
                    label: '$_bands',
                    onChanged: (value) {
                      if (value.round() == _bands) return;
                      setState(() => _bands = value.round());
                      _changeColors();
                    },
                  ),
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: _playing ? '暂停' : '播放',
                  icon: Icon(_playing ? Icons.pause_circle_filled : Icons.play_circle_fill),
                  onPressed: () {
                    setState(() => _playing = !_playing);
                    _startTimer();
                  },
                ),
                IconButton(
                  tooltip: '重新开始',
                  icon: const Icon(Icons.replay),
                  onPressed: () {
                    _data.reset();
                    _refresh();
                    setState(() => _playing = true);
                    _startTimer();
                  },
                ),
                const Text('250 ms / 列', style: TextStyle(fontSize: 12)),
              ],
            ),
          ],
        ),
      ),
      Expanded(
        child: LayoutBuilder(
          builder: (context, constraints) => Scrollbar(
            controller: _scroll,
            thumbVisibility: true,
            child: SingleChildScrollView(
              controller: _scroll,
              child: SizedBox(
                width: constraints.maxWidth,
                height: _chartHeight,
                child: MouseRegion(
                  onHover: (event) => _cursor.value = event.localPosition.dx,
                  child: Listener(
                    onPointerDown: (event) => _cursor.value = event.localPosition.dx,
                    onPointerMove: (event) => _cursor.value = event.localPosition.dx,
                    child: Stack(
                      children: [
                        Positioned.fill(child: Chart(_option)),
                        ValueListenableBuilder<double>(
                          valueListenable: _cursor,
                          builder: (context, x, _) => Positioned(
                            left: x.clamp(0, math.max(0, constraints.maxWidth - 1)),
                            top: _marginTop - 6,
                            bottom: 1,
                            child: const IgnorePointer(
                              child: SizedBox(width: 1, child: ColoredBox(color: Colors.black)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

class _HorizonBuffer {
  math.Random _random = math.Random(42);
  late List<Float64List> _series;
  int _head = 0;
  int _width = 0;
  late DateTime then;
  List<Color> _colors = const [];
  ui.Image? _image;

  _HorizonBuffer() {
    reset();
  }

  double _walk(double value) => (value + (_random.nextDouble() - 0.5) * 0.05).clamp(0, 1);

  void reset() {
    _random = math.Random(42);
    _head = 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    then = DateTime.fromMillisecondsSinceEpoch(
      now ~/ _period.inMilliseconds * _period.inMilliseconds,
    );
    _series = List.generate(_seriesCount, (_) {
      var value = 0.0;
      return Float64List.fromList(List.generate(_sampleCount, (_) => value = _walk(value)));
    });
    _invalidate();
  }

  void setColors(List<Color> colors) {
    _colors = colors;
    _invalidate();
  }

  void _invalidate() {
    _image?.dispose();
    _image = null;
  }

  ui.Image imageFor(int width) {
    if (_width != width) {
      _width = width;
      _invalidate();
    }
    return _image ??= _render();
  }

  void advance() {
    for (final row in _series) {
      row[_head] = _walk(row[(_head + _sampleCount - 1) % _sampleCount]);
    }
    _head = (_head + 1) % _sampleCount;
    then = then.add(_period);
    if (_image == null) return;
    final previous = _image!;
    _image = _render(previous);
    previous.dispose();
  }

  ui.Image _render([ui.Image? previous]) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final paint = Paint()..isAntiAlias = false;
    canvas.drawColor(Colors.white, BlendMode.src);
    if (previous != null) {
      // 历史画面只左移一列，新一帧仅绘制最右侧的采样值
      canvas.drawImage(previous, const Offset(-1, 0), paint);
      canvas.drawRect(
        Rect.fromLTWH(_width - 1, 0, 1, (_seriesCount * _rowStride).toDouble()),
        paint..color = Colors.white,
      );
    }
    final count = previous == null ? math.min(_width, _sampleCount) : 1;
    for (var row = 0; row < _seriesCount; row++) {
      for (var column = 0; column < count; column++) {
        final sample = (_head + _sampleCount - count + column) % _sampleCount;
        final height = (_series[row][sample] * _colors.length * _step).round();
        final x = (_width - count + column).toDouble();
        for (var band = 0; band < _colors.length; band++) {
          final top = math.max(0, (band + 1) * _step - height);
          if (top >= _step) continue;
          canvas.drawRect(
            Rect.fromLTRB(
              x,
              (row * _rowStride + top).toDouble(),
              x + 1,
              (row * _rowStride + _step).toDouble(),
            ),
            paint..color = _colors[band],
          );
        }
      }
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync(_width, _seriesCount * _rowStride);
    picture.dispose();
    return image;
  }

  void dispose() => _invalidate();
}

class _RealtimeHorizonLayout extends StaticMarkLayout {
  final _HorizonBuffer data;

  const _RealtimeHorizonLayout(this.data);

  @override
  void layout(CoreMarkView view, List<MarkElement> elementList) {
    if (view.width <= 0) return;
    for (final element in elementList.whereType<LeafElement>()) {
      element.attr = _RealtimeHorizonAttr(
        _RealtimeHorizonShape(data.imageFor(view.width.ceil()).clone(), data.then, view.width),
      );
    }
  }
}

class _RealtimeHorizonAttr extends LayoutAttr {
  final _RealtimeHorizonShape shape;

  _RealtimeHorizonAttr(this.shape);

  @override
  Shape toShape(
    MarkView view,
    MarkElement element,
    ShapeSpec type,
    LineStyle lineStyle,
    List<double> dash,
  ) => shape;
}

class _RealtimeHorizonShape extends Shape with ShapeMixin {
  final ui.Image image;
  final DateTime then;
  final double width;
  late final _labels = List.generate(_seriesCount, (index) => _text('$index'));
  late final _ticks = _makeTicks();

  _RealtimeHorizonShape(this.image, this.then, this.width);

  TextPainter _text(String text) => TextPainter(
    text: TextSpan(
      text: text,
      style: const TextStyle(fontFamily: 'NotoSansSC', fontSize: 10, color: Colors.black),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  List<(double, TextPainter)> _makeTicks() {
    final start = then.subtract(Duration(milliseconds: (_period.inMilliseconds * width).round()));
    final ticks = <(double, TextPainter)>[];
    for (final tick in d3Time(start, then, math.max(1, (width / 80).round()), null, false)) {
      final x =
          (tick.millisecondsSinceEpoch - start.millisecondsSinceEpoch) / _period.inMilliseconds;
      if (x < 10 || x >= width - 10) continue;
      final label = [
        tick.hour,
        tick.minute,
        tick.second,
      ].map((v) => '$v'.padLeft(2, '0')).join(':');
      ticks.add((x, _text(label)));
    }
    return ticks;
  }

  @override
  Boundary onBoundary() => RectBoundary.fromLTWH(0, 0, width, _chartHeight);

  @override
  Path getPath() => Path()..addRect(boundary.asRect);

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) => false;

  @override
  List<Curve> onBuildSegments() => const [];

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, double animateT) {
    canvas.drawImage(
      image,
      const Offset(0, _marginTop),
      Paint()..filterQuality = FilterQuality.none,
    );
    final paint = Paint()..color = Colors.black;
    for (final (x, label) in _ticks) {
      canvas.drawLine(Offset(x, _marginTop), Offset(x, _marginTop - 6), paint);
      label.paint(canvas.canvas, Offset(x - label.width / 2, _marginTop - 9 - label.height));
    }
    for (var row = 0; row < _seriesCount; row++) {
      final label = _labels[row];
      label.paint(
        canvas.canvas,
        Offset(4, _marginTop + row * _rowStride + (_rowStride - label.height) / 2),
      );
    }
  }

  @override
  void dispose() {
    image.dispose();
    for (final label in _labels) {
      label.dispose();
    }
    for (final (_, label) in _ticks) {
      label.dispose();
    }
    super.dispose();
  }
}
