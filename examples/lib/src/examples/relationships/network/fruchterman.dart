import 'dart:math' show min;

import 'package:graviz/graviz.dart' as g;
import 'package:graviz_graph/graviz_graph.dart';
import 'package:material_ui/material_ui.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'force_controls.dart';

void main() => runApp(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(fontFamily: 'NotoSansSC'),
    home: const Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(child: _FruchtermanExample()),
    ),
  ),
);

final fruchtermanExample = ExampleItem.of(
  'Fruchterman 聚类布局',
  'assets/previews/relationships/network/fruchterman.png',
  sourceCode: exampleSources['relationships/network/fruchterman.dart']!,
  builder: (_) => const _FruchtermanExample(),
);

const _teams = {'研发': Color(0xFF3673EC), '设计': Color(0xFF8858DE), '产品': Color(0xFFF38338), '运营': Color(0xFF0AAF92)};

// 每个节点代表一名成员，彩色连线表示组内协作，灰线表示跨组协作。
g.Graph<String, String> _collaborationGraph() {
  final graph = g.Graph<String, String>();
  final teams = _teams.keys.toList();
  for (final team in teams) {
    for (var i = 0; i < 16; i++) {
      graph.addVertex('$team$i', value: team);
    }
  }

  void link(String a, String b, [String? team]) => graph.addEdge(id: '$a-$b', fromVid: a, toVid: b, value: team);

  for (var t = 0; t < teams.length; t++) {
    final team = teams[t];
    for (var i = 1; i < 16; i++) {
      link('$team${(i - 1) ~/ 3}', '$team$i', team);
    }
    for (final (a, b) in [(0, 4), (0, 7), (0, 10), (2, 5), (3, 9), (6, 13), (8, 11), (12, 15)]) {
      link('$team$a', '$team$b', team);
    }
    final next = teams[(t + 1) % teams.length];
    for (final (a, b) in [(5, 8), (9, 14), (11, 6), (15, 12)]) {
      link('$team$a', '$next$b');
    }
  }
  return graph;
}

class _Settings {
  bool clustering = true;
  double clusterGravity = 5;
  double gravity = 5.4;
  double speed = 98;
}

// 滑块更新时，FruchtermanLayout 会从已有坐标继续模拟。
// 切换布局、重播和重置时才清空坐标，让两种模式从同一组初始位置出发。
class _PreviewLayout extends FruchtermanLayout<String, String> {
  _PreviewLayout(g.Graph<String, String> graph)
    : super(
        seed: 54,
        nodeClusterBy: (node) => node.data,
        maxIterations: 63,
        maxFrameBudget: Duration.zero,
        nodeSizeFun: (node) => Size.square(8 + 2.3 * graph.degreeOf(node.id).outDegree),
      );

  var settings = _Settings();
  bool restart = false;

  @override
  bool get clustering => settings.clustering;
  @override
  double get clusterGravity => settings.clusterGravity;
  @override
  double get gravity => settings.gravity;
  @override
  double get speed => settings.speed;

  @override
  FruchtermanSimulation onBuildTickData(g.CoreMarkView view, FruchtermanRuntime<String, String> layout) {
    if (restart) {
      _autoZoom = 1;
      restart = false;
      for (final entry in layout.vertexNodeMap.entries) {
        layout[entry.key] = buildVertexAttr(entry.value, entry.key);
      }
    }
    return super.onBuildTickData(view, layout);
  }

  double _autoZoom = 1;

  @override
  g.HandleResult onTickLayout(
    g.CoreMarkView view,
    FruchtermanRuntime<String, String> layout,
    int tickIndex,
    double deltaTime,
    FruchtermanSimulation tickData,
  ) {
    final result = super.onTickLayout(view, layout, tickIndex, deltaTime, tickData);
    final camera = view.coord.worldCamera;
    // 低重力会让节点扩散到画布外。只调整相机，用户手动缩放后保留其视角。
    if (camera == null || camera.x.zoom != _autoZoom) return result;
    final cx = view.width / 2;
    final cy = view.height / 2;
    var zoom = 1.0;
    for (final vertex in layout.vertexNodeMap.keys) {
      final attr = layout[vertex];
      final margin = attr.r + 8;
      zoom = min(zoom, cx / ((attr.x - cx).abs() + margin));
      zoom = min(zoom, cy / ((attr.y - cy).abs() + margin));
    }
    // 留出少量缩放余量，避免节点在边缘振荡时画面不断抖动。
    if (zoom < _autoZoom || zoom > _autoZoom + 0.04 || result.isStopped) {
      camera.zoomAtView(zoom);
      _autoZoom = camera.x.zoom;
    }
    return result;
  }
}

class _FruchtermanExample extends StatefulWidget {
  const _FruchtermanExample();

  @override
  State<_FruchtermanExample> createState() => _FruchtermanExampleState();
}

class _FruchtermanExampleState extends State<_FruchtermanExample> {
  final _graph = _collaborationGraph();
  late final _provider = ConstGraphDataProvider(_graph);
  late final _layout = _PreviewLayout(_graph);
  final _zoom = g.CoordZoomInteraction(enableY: true, allowLessOne: true);
  late final _option = g.ChartOption.custom(
    animation: g.AnimationSpec.none,
    legend: g.Legend.none,
    toolTip: null,
    interactions: [GNodeDragInteraction<String, String>(), _zoom, g.CoordPanInteraction(enableYDrag: true)],
    marks: [
      GraphMark<String, String>(
        id: 'fruchterman',
        layout: _layout,
        dataProvider: _provider,
        encoders: [
          g.keyOf((node) => node.id),
          g.styleOf((node) => g.PaintStyle(fillColor: _teams[node.data], strokeColor: Colors.white, strokeWidth: 1.6)),
        ],
        edgeStyle: (edge) => edge.data == null
            ? const g.PaintStyle.stroke(strokeColor: Color(0xFFCBD4E0), strokeWidth: 1.2)
            : g.PaintStyle.stroke(strokeColor: _teams[edge.data]!.withValues(alpha: 0.42), strokeWidth: 1.6),
      ),
    ],
  );

  void _change(VoidCallback update) {
    setState(update);
    _option.requestLayout('fruchterman');
  }

  void _replay() {
    _zoom.resetZoom();
    _layout.restart = true;
    _option.requestLayout('fruchterman');
  }

  void _reset() {
    setState(() => _layout.settings = _Settings());
    _replay();
  }

  @override
  void dispose() {
    for (final interaction in _option.interactions) {
      interaction.dispose();
    }
    _layout.dispose();
    _provider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ForceLayoutDemo(
    chart: g.Chart(_option),
    onReplay: _replay,
    onReset: _reset,
    legend: [
      for (final team in _teams.entries)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.circle, color: team.value, size: 11),
            const SizedBox(width: 5),
            Text(team.key, style: const TextStyle(fontSize: 13, color: Color(0xFF334155))),
          ],
        ),
    ],
    controls: _controls,
  );

  List<Widget> _controls(bool compact) {
    final s = _layout.settings;
    return [
      SegmentedButton<bool>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: false, label: Text('普通布局')),
          ButtonSegment(value: true, label: Text('按团队聚类')),
        ],
        style: forceModeStyle,
        selected: {s.clustering},
        onSelectionChanged: (values) {
          setState(() => s.clustering = values.single);
          _replay();
        },
      ),
      forceSlider(
        '聚类引力',
        s.clusterGravity,
        (v) => _change(() => s.clusterGravity = v),
        max: 12,
        compact: compact,
        enabled: s.clustering,
        hint: s.clustering ? '越大，同一团队的成员越靠近。' : '切换到按团队聚类后可调节。',
      ),
      forceSlider(
        '全局重力',
        s.gravity,
        (v) => _change(() => s.gravity = v),
        max: 12,
        compact: compact,
        hint: '越大，整个网络越靠近画布中心。',
      ),
      forceSlider(
        '速度',
        s.speed,
        (v) => _change(() => s.speed = v),
        max: 180,
        compact: compact,
        digits: 0,
        hint: '控制每一步的移动上限，设为 0 暂停。',
      ),
      if (!compact) ...[
        const SizedBox(height: 24),
        const Divider(height: 1, color: Color(0xFFE4EAF2)),
        const SizedBox(height: 16),
        const Text('拖动节点或平移画布，滚轮或双指缩放。\n点击图例旁的回放按钮，用当前参数重新演示。', style: forceHintStyle),
      ],
    ];
  }
}
