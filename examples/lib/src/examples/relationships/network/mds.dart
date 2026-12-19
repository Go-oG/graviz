import 'dart:math' show max, min, sqrt;

import 'package:graviz/graviz.dart' as g;
import 'package:graviz_graph/graviz_graph.dart';
import 'package:material_ui/material_ui.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'common.dart';

void main() => runApp(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(fontFamily: 'NotoSansSC'),
    home: const Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(child: _MdsExample()),
    ),
  ),
);

final mdsLayoutExample = ExampleItem.of(
  'MDS 布局',
  'assets/previews/relationships/network/mds.png',
  sourceCode: exampleSources['relationships/network/mds.dart']!,
  builder: (_) => const _MdsExample(),
);

const _route = Color(0xFF184691);
const _direct = Color(0xFFDE6226);
const _ink = Color(0xFF182F50);
const _hint = TextStyle(fontSize: 13, color: Color(0xFF586D88), height: 1.55);
const _defaultStep = 110.0;

// 复用图和布局实例。异步布局完成后读取真实坐标，供测距和标注使用。
class _Projection extends GraphMDSLayout<String, double> {
  _Projection(g.Graph<String, double> graph, this.onReady)
    : super(
        center: const [g.Num.percent(.54), g.Num.percent(.58)],
        nodeSizeFun: (v) => Size.square(18 + 3 * sqrt(graph.degreeOf(v.id).outDegree)),
      );

  final ValueChanged<Map<String, Offset>> onReady;
  double step = _defaultStep;
  bool separate = true;

  @override
  double get linkDistance => step;
  @override
  bool get preventOverlap => separate;

  @override
  Future<void> onLayout(g.CoreMarkView view, GRectRuntime<String, double> runtime, g.LayoutCallback callback) async {
    await super.onLayout(view, runtime, callback);
    if (!callback.active || view.isDisposed) return;
    onReady({for (final v in runtime.vertexNodeMap.keys) v.id: runtime[v].center});
  }
}

class _MdsExample extends StatefulWidget {
  const _MdsExample();

  @override
  State<_MdsExample> createState() => _MdsExampleState();
}

class _MdsExampleState extends State<_MdsExample> {
  final _graph = buildMiserablesGraph();
  final _zoom = TransformationController();
  late final _provider = ConstGraphDataProvider(_graph);
  late final _selection = GSelectionModel(_graph);
  // 和 MDS 一样，最短路径只统计连线数，忽略原始数据中的共现次数。
  late final _measure = GPathHighlightInteraction<String, double>(
    selection: _selection,
    direction: GTraversalDir.both,
    useEdgeWeights: false,
  );
  Map<String, Offset> _points = {};
  bool _updating = false;
  late final _layout = _Projection(_graph, (points) {
    if (!mounted) return;
    setState(() {
      _points = points;
      _updating = false;
    });
  });

  // group 保存在节点的 weight 中。节点越大，直接相连的人物越多。
  static const _groups = [
    Color(0xFF64748B),
    Color(0xFF8858DE),
    Color(0xFF3673EC),
    Color(0xFFF38338),
    Color(0xFFDF5489),
    Color(0xFF0AAF92),
    Color(0xFF0EA5C0),
    Color(0xFFB8784E),
    Color(0xFFE9A01A),
    Color(0xFF78AE42),
    Color(0xFFDC595D),
  ];
  late final _option = g.ChartOption.custom(
    animation: g.AnimationSpec.none,
    legend: g.Legend.none,
    theme: g.ChartTheme.light.copyWith(background: Colors.transparent),
    interactions: [
      _measure,
      g.TooltipInteraction(events: const [g.TriggerEvent.hover]),
    ],
    marks: [
      GraphMark<String, double>(
        id: 'mds',
        // 最短路径单独描线，选取人物时保留所有节点的分组色。
        stateResolver: (_) => null,
        layout: _layout,
        dataProvider: _provider,
        encoders: [
          g.keyOf((v) => v.id),
          g.styleOf(
            (v) => g.PaintStyle(fillColor: _groups[v.weight.toInt()], strokeColor: Colors.white, strokeWidth: 1.7),
          ),
        ],
        edgeStyle: (_) => const g.PaintStyle.stroke(strokeColor: Color(0x6055749D), strokeWidth: 1.2),
        tooltip: g.Tooltip(
          item: g.TooltipItemSpec.format<g.Vertex<String>>(
            title: (v) => v.id,
            value: (v) => '直接关系 ${_graph.degreeOf(v.id).outDegree} 人',
          ),
        ),
      ),
    ],
  );

  @override
  void initState() {
    super.initState();
    _defaultPair();
    _selection.addListener(_refresh);
  }

  void _defaultPair() => _measure.showPath(_graph.vertexOf('Jondrette'), _graph.vertexOf('Myriel'));

  void _refresh() => setState(() {});

  void _change({double? step, bool? separate}) {
    setState(() {
      _updating = true;
      _layout.step = step ?? _layout.step;
      _layout.separate = separate ?? _layout.separate;
    });
    _option.requestLayout('mds');
  }

  void _reset() {
    _zoom.value = Matrix4.identity();
    _defaultPair();
    _change(step: _defaultStep, separate: true);
  }

  @override
  void dispose() {
    _selection.removeListener(_refresh);
    for (final interaction in _option.interactions) {
      interaction.dispose();
    }
    _selection.dispose();
    _provider.dispose();
    _layout.dispose();
    _zoom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final path = _measure.path;
    final nodes = path?.nodes ?? _selection.selectedNodes.toList();
    final points = [
      for (final v in nodes)
        if (_points[v.id] != null) _points[v.id]!,
    ];
    final distance = path == null || points.isEmpty || _updating ? null : (points.first - points.last).distance;
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 740;
        return Flex(
          direction: wide ? Axis.horizontal : Axis.vertical,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _plot(points, wide)),
            SizedBox(
              width: wide ? 288 : null,
              height: wide ? null : min(236, constraints.maxHeight * .44),
              child: _panel(path, distance, wide),
            ),
          ],
        );
      },
    );
  }

  Widget _plot(List<Offset> points, bool wide) => Column(
    children: [
      Padding(
        padding: EdgeInsets.symmetric(vertical: wide ? 10 : 2),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.center,
          spacing: 12,
          children: [
            const Text(
              '《悲惨世界》人物关系',
              style: TextStyle(color: _ink, fontSize: 16, fontWeight: FontWeight.w600),
            ),
            Text('${_graph.vertexCount} 人 · ${_graph.edgeCount} 条关系', style: _hint),
          ],
        ),
      ),
      if (!wide) const Text('蓝色实线为最短路径，橙色虚线为投影距离。', style: _hint),
      Expanded(
        child: InteractiveViewer(
          transformationController: _zoom,
          maxScale: 4,
          child: FittedBox(
            child: SizedBox(
              width: 640,
              height: 600,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(painter: _DistanceLines(points)),
                  g.Chart(_option),
                  if (points.length > 1 && (points.first - points.last).distance < 22)
                    _marker((points.first + points.last) / 2, 'AB')
                  else ...[
                    if (points.isNotEmpty) _marker(points.first, 'A'),
                    if (points.length > 1) _marker(points.last, 'B'),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _marker(Offset p, String letter) => Positioned(
    left: p.dx - 17,
    top: p.dy - 17,
    child: IgnorePointer(
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _ink,
          border: Border.all(color: Colors.white, width: 2),
        ),
        child: Text(
          letter,
          style: TextStyle(color: Colors.white, fontSize: letter.length > 1 ? 13 : 17, fontWeight: FontWeight.w700),
        ),
      ),
    ),
  );

  Widget _panel(GraphPathResult<String, double>? path, double? distance, bool wide) {
    final hops = path?.edges.length;
    final target = hops == null ? null : hops * _layout.step;
    final scale = max(1.0, max(target ?? 0.0, distance ?? 0.0));
    final prompt = _measure.start == null ? '点击人物选择起点 A' : '再次点击，选择终点 B';
    final instruction = path == null ? prompt : '依次点击两个人物，比较距离。';
    final label = path == null ? (_measure.start?.id ?? '未选择人物') : '${_measure.start!.id}  →  ${_measure.end!.id}';
    return Container(
      decoration: BoxDecoration(color: const Color(0xFFF7F9FD), borderRadius: BorderRadius.circular(16)),
      child: ListView(
        padding: EdgeInsets.symmetric(horizontal: wide ? 20 : 12, vertical: wide ? 18 : 0),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  wide ? '距离对比' : label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: _ink, fontSize: wide ? 18 : 14, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton.icon(
                onPressed: _reset,
                icon: const Icon(Icons.restart_alt_rounded, size: 18),
                label: const Text('重置'),
                style: TextButton.styleFrom(foregroundColor: _route),
              ),
            ],
          ),
          if (wide) ...[
            const Divider(color: Color(0xFFDFE6F1)),
            const SizedBox(height: 12),
            Text(
              label,
              style: const TextStyle(color: _ink, fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(instruction, style: _hint),
            const SizedBox(height: 22),
          ],
          _reading(hops == null ? '理想距离' : '理想距离 · $hops 跳', target, scale, _route, wide),
          _reading('投影距离', distance, scale, _direct, wide),
          if (wide) ...[
            const SizedBox(height: 12),
            const Text('蓝色实线标出最短路径。跳数乘以每跳长度，得到理想距离。MDS 尽量让每对人物的直线距离（橙色虚线）接近这个值。', style: _hint),
            const SizedBox(height: 24),
            const Divider(color: Color(0xFFDFE6F1)),
            const SizedBox(height: 18),
          ],
          Row(
            children: [
              const Text(
                '每跳长度',
                style: TextStyle(color: _ink, fontWeight: FontWeight.w500),
              ),
              if (wide) const Spacer() else Expanded(child: _slider()),
              Text(
                '${_layout.step.round()}',
                style: const TextStyle(fontWeight: FontWeight.w600, color: _route),
              ),
            ],
          ),
          if (wide) _slider(),
          Row(
            children: [
              const Text(
                '防止重叠',
                style: TextStyle(color: _ink, fontWeight: FontWeight.w500),
              ),
              const Spacer(),
              Switch(
                value: _layout.separate,
                activeTrackColor: _route,
                onChanged: (v) => _change(separate: v),
              ),
            ],
          ),
          if (wide)
            const Text('关闭后可查看原始 MDS 坐标。颜色表示人物分组，节点大小反映直接关系的数量。', style: _hint)
          else
            Text(instruction, style: _hint),
        ],
      ),
    );
  }

  Widget _slider() => Slider(
    min: 60,
    max: 120,
    divisions: 12,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    activeColor: _route,
    value: _layout.step,
    onChanged: (value) => _change(step: value),
  );

  Widget _reading(String title, double? value, double scale, Color color, bool wide) {
    final bar = LinearProgressIndicator(
      value: (value ?? 0) / scale,
      color: color,
      backgroundColor: const Color(0xFFE4EBF5),
      stopIndicatorColor: Colors.transparent,
      trackGap: 0,
      minHeight: 6,
      borderRadius: BorderRadius.circular(4),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: wide ? 58 : 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              SizedBox(
                width: wide ? null : 94,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(title, style: const TextStyle(color: _ink, fontSize: 13)),
                ),
              ),
              if (wide)
                const Spacer()
              else
                Expanded(
                  child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: bar),
                ),
              SizedBox(
                width: wide ? null : 42,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    value?.round().toString() ?? '—',
                    style: TextStyle(color: color, fontSize: wide ? 18 : 14, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
          if (wide) ...[const SizedBox(height: 8), bar],
        ],
      ),
    );
  }
}

// 两种标注与图表共用布局坐标，缩放和平移后仍对齐节点中心。
class _DistanceLines extends CustomPainter {
  final List<Offset> points;
  const _DistanceLines(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final pen = Paint()
      ..color = _route
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (var i = 1; i < points.length; i++) {
      canvas.drawLine(points[i - 1], points[i], pen);
    }
    final delta = points.last - points.first;
    final length = delta.distance;
    if (length == 0) return;
    final direction = delta / length;
    pen
      ..color = _direct
      ..strokeWidth = 3;
    for (var d = 0.0; d < length; d += 12) {
      canvas.drawLine(points.first + direction * d, points.first + direction * min(d + 6, length), pen);
    }
  }

  @override
  bool shouldRepaint(_DistanceLines oldDelegate) => oldDelegate.points != points;
}
