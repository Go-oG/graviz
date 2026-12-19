import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:graviz/graviz.dart' as g;
import 'package:graviz_graph/graviz_graph.dart';
import 'package:graviz_word_cloud/graviz_word_cloud.dart';
import 'package:material_ui/material_ui.dart';

import '../../../model/base.dart';
import '../../relationships/tree/controls.dart' as controls;
import '../../source_code.g.dart';
import 'cloud_layout.dart';
import 'shared.dart';

final shapeWordleExample = ExampleItem.of(
  'Graviz 形状词云（ShapeWordle）',
  'assets/previews/charts/text/shape_wordle.png',
  sourceCode: exampleSources['charts/text/shape_wordle.dart']!,
  builder: (_) => const _GravizWordCloud(),
);

const _size = Size(960, 360);
const _defaultText = 'Graviz';
const _colors = [
  Color(0xff193d88),
  Color(0xff1267d8),
  Color(0xff008b9a),
  Color(0xff3142ac),
  Color(0xff009487),
  Color(0xff173e84),
  Color(0xffeb632d),
  Color(0xff1579e7),
];

class _GravizWordCloud extends StatefulWidget {
  const _GravizWordCloud();

  @override
  State<_GravizWordCloud> createState() => _GravizWordCloudState();
}

class _Settings {
  String maskText = _defaultText;
  LinearFontScalar font = const LinearFontScalar(9, 21);
  int padding = 0;
  int angle = -90;
  bool rotateAll = false;
  int coreCount = 12;
  bool autoScale = false;
}

// 复用 GraphMark 和可见顶点。每轮重新开始角度序列，避免调节其他参数时旋转位置跳变。
final class _PreviewLayout extends ShapeWordleLayout<Object> {
  _PreviewLayout({required super.style});

  var settings = _Settings();
  final placed = ValueNotifier<int?>(null);
  AngleGenerator? _angles;
  late final ByteData gravizMask;
  late ByteData _pixels = gravizMask;
  String _maskText = _defaultText;

  // 图片和布局使用同一坐标系，外层 FittedBox 整体缩放词云。
  @override
  bool Function(int, int) get mask =>
      (x, y) => _pixels.getUint8((y * _size.width.toInt() + x) * 4 + 3) >= 128;
  @override
  LinearFontScalar get fontScalar => settings.font;
  @override
  int get padding => settings.padding;
  @override
  int get coreWordCount => settings.coreCount;
  @override
  bool get autoScale => settings.autoScale;
  @override
  AngleGenerator? get angleGenerator => _angles;

  @override
  void stopLayout() {
    super.stopLayout();
    _angles = null;
  }

  @override
  void dispose() {
    super.dispose();
    placed.dispose();
  }

  @override
  Future<void> onLayout(
    g.CoreMarkView view,
    GraphLayoutRuntime<WeightedWord, Object, WordLayoutAttr, g.NoneLayoutAttr> dr,
    g.LayoutCallback ref,
  ) async {
    final angles = settings.rotateAll ? AngleGenerator.degrees(settings.angle) : _WordAngles(settings.angle);
    _angles = angles;
    bool active() => ref.active && identical(_angles, angles);
    final text = settings.maskText;
    if (text != _maskText) {
      final pixels = text == _defaultText ? gravizMask : await _renderMask(text);
      if (!active()) return;
      _pixels = pixels;
      _maskText = text;
    }
    await super.onLayout(view, dr, ref);
    if (active()) {
      placed.value = dr.vertexNodeMap.keys.where((v) => dr[v].placed).length;
    }
  }
}

class _GravizWordCloudState extends State<_GravizWordCloud> {
  static const _markId = 'graviz-word-cloud';
  final _graph = g.Graph<WeightedWord, Object>();
  final _wordColors = <WeightedWord, Color>{};
  late final _provider = ConstGraphDataProvider(_graph);
  late final _data = _loadData();
  late final _maskInput = TextEditingController(text: _defaultText)..addListener(_maskChanged);
  Timer? _pending;

  late final _layout = _PreviewLayout(
    style: (word) =>
        g.LabelStyle.text(fontFamily: textFont, fontWeight: FontWeight.w800, height: 1.04, color: _wordColors[word]),
  );

  late final _option = g.ChartOption.custom(
    marks: [GraphMark<WeightedWord, Object>(id: _markId, dataProvider: _provider, layout: _layout, drawEdge: false)],
    animation: g.AnimationSpec.none,
    interactions: const [],
    toolTip: null,
  );

  Future<int> _loadData() async {
    final (words, pixels) = await (
      assetWords('assets/data/alipay/antv-keywords.json', field: 'name'),
      _loadMask(),
    ).wait;
    if (!mounted) return 0;
    _layout.gravizMask = pixels;
    // ShapeWordle 按权重稳定排序，同权重时优先给长词预留位置。
    words.removeWhere((word) => word.word.trim().isEmpty);
    words.sort((a, b) => b.word.length.compareTo(a.word.length));
    for (final (index, word) in words.indexed) {
      _graph.addVertex('word-$index', value: word);
      _wordColors[word] = _colors[index % _colors.length];
    }
    return words.length;
  }

  void _maskChanged() {
    final value = _maskInput.value;
    // 中文输入法上屏前只更新输入框，不用拼音中间态创建遮罩。
    if (!value.composing.isCollapsed) return;
    final text = value.text.trim();
    final next = text.isEmpty ? _defaultText : text;
    if (next != _layout.settings.maskText) {
      _change(() => _layout.settings.maskText = next);
    }
  }

  void _reset() {
    _change(() => _layout.settings = _Settings(), immediate: true);
    _maskInput.text = _defaultText;
  }

  void _change(VoidCallback edit, {bool immediate = false}) {
    _pending?.cancel();
    _layout.stopLayout();
    _layout.placed.value = null;
    setState(edit);
    // 合并连续输入和拖动产生的遮罩绘制与词云重排请求。
    void update() => _option.requestLayout(_markId);
    if (immediate) {
      update();
    } else {
      _pending = Timer(const Duration(milliseconds: 100), update);
    }
  }

  @override
  void dispose() {
    _pending?.cancel();
    _maskInput.dispose();
    _layout.dispose();
    _provider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<int>(
    future: _data,
    builder: (context, snapshot) {
      if (snapshot.hasError) return const Center(child: Text('词云加载失败'));
      final count = snapshot.data;
      if (count == null) return const Center(child: CircularProgressIndicator());
      final s = _layout.settings;
      return controls.TreePanel(
        onReset: _reset,
        controls: [
          controls.section('遮罩文字'),
          TextField(
            key: const ValueKey('遮罩文字'),
            controller: _maskInput,
            autocorrect: false,
            style: const TextStyle(fontFamily: textFont, fontSize: 14, color: Color(0xFF203A59)),
            decoration: const InputDecoration(
              hintText: _defaultText,
              isDense: true,
              filled: true,
              fillColor: Colors.white,
              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(7))),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(7)),
                borderSide: BorderSide(color: Color(0xFFDCE5F0)),
              ),
            ),
          ),
          controls.section('文字'),
          _fontRange(s),
          controls.slider('词间距', s.padding.toDouble(), (v) => _change(() => s.padding = v.toInt()), max: 10),
          controls.slider(
            '旋转角度',
            s.angle.toDouble(),
            (v) => _change(() => s.angle = v.toInt()),
            min: -90,
            max: 90,
            unit: '°',
          ),
          controls.choice('旋转方式', s.rotateAll, const {
            false: '每三个词转一个',
            true: '全部词旋转',
          }, (v) => _change(() => s.rotateAll = v, immediate: true)),
          const SizedBox(height: 12),
          const Divider(height: 1),
          controls.section('布局'),
          controls.slider(
            '核心词数量',
            s.coreCount.toDouble(),
            (v) => _change(() => s.coreCount = v.toInt()),
            max: count.toDouble(),
            unit: ' 个',
          ),
          controls.toggle('自动缩放', s.autoScale, (v) => _change(() => s.autoScale = v, immediate: true)),
          Text(
            s.autoScale ? '以所选字号为基础，按遮罩面积统一缩放。' : '按所选字号排版，空间不足时跳过放不下的词。',
            style: const TextStyle(fontSize: 12, height: 1.6, color: Color(0xFF63738A)),
          ),
          const SizedBox(height: 18),
          ValueListenableBuilder<int?>(
            valueListenable: _layout.placed,
            builder: (_, placed, _) => Text(
              placed == null ? '正在排版…' : '已放置 $placed / $count 个词',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
        child: fittedTextChart(_size, _option),
      );
    },
  );

  Widget _fontRange(_Settings s) => Column(
    children: [
      Row(
        children: [
          const Expanded(child: Text('字号范围')),
          Text(
            '${s.font.minFont} – ${s.font.maxFont} px',
            style: const TextStyle(color: Color(0xFF2366B4), fontWeight: FontWeight.w600),
          ),
        ],
      ),
      SizedBox(
        height: 32,
        child: SliderTheme(
          data: const SliderThemeData(
            trackHeight: 3,
            minThumbSeparation: 0,
            rangeThumbShape: RoundRangeSliderThumbShape(enabledThumbRadius: 7, elevation: 0),
          ),
          child: RangeSlider(
            key: const ValueKey('字号范围'),
            padding: const EdgeInsets.symmetric(horizontal: 9),
            min: 5,
            max: 48,
            values: RangeValues(s.font.minFont.toDouble(), s.font.maxFont.toDouble()),
            semanticFormatterCallback: (v) => '字号 ${v.round()} px',
            onChanged: (range) {
              final min = range.start.round(), max = range.end.round();
              if (min >= max || (min == s.font.minFont && max == s.font.maxFont)) return;
              _change(() => s.font = LinearFontScalar(min, max));
            },
          ),
        ),
      ),
    ],
  );
}

Future<ByteData> _loadMask() async {
  final bytes = await rootBundle.load('assets/images/charts/text/graviz-mask.png');
  final codec = await ui.instantiateImageCodec(
    Uint8List.sublistView(bytes),
    targetWidth: _size.width.toInt(),
    targetHeight: _size.height.toInt(),
  );
  try {
    return await _readPixels((await codec.getNextFrame()).image);
  } finally {
    codec.dispose();
  }
}

// 只在遮罩文字变化时绘制一次。保留透明背景和字形孔洞，复用原图的 alpha 判定。
Future<ByteData> _renderMask(String text) async {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: const TextStyle(
        fontFamily: textFont,
        fontSize: 240,
        height: 1,
        fontWeight: FontWeight.w900,
        fontVariations: [ui.FontVariation('wght', 900)],
        color: Colors.black,
      ),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout();
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final scale = math.min((_size.width - 32) / painter.width, (_size.height - 40) / painter.height);
  canvas.translate(_size.width / 2, _size.height / 2);
  canvas.scale(scale);
  painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
  painter.dispose();
  final picture = recorder.endRecording();
  try {
    return await _readPixels(await picture.toImage(_size.width.toInt(), _size.height.toInt()));
  } finally {
    picture.dispose();
  }
}

Future<ByteData> _readPixels(ui.Image image) async {
  try {
    return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  } finally {
    image.dispose();
  }
}

// 混排模式让每组三个词中的第二个按指定角度旋转。
class _WordAngles extends AngleGenerator {
  _WordAngles(int degrees) : super.fromList([0, degrees * math.pi / 180, 0]);

  @override
  double randomNext() => next();
}
