import 'dart:math' show min, pi;

import 'package:graviz/graviz.dart' as g;
import 'package:graviz_graph/graviz_graph.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../model/base.dart';
import '../../../source_code.g.dart';
import '../force_controls.dart';
import 'miserables.dart';

void main() => runApp(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(fontFamily: 'NotoSansSC'),
    home: const Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(child: _ForceDirectedExample()),
    ),
  ),
);

final forceDirectedExample = ExampleItem.of(
  '力导向布局',
  'assets/previews/relationships/network/force/force_directed.png',
  sourceCode: exampleSources['relationships/network/force/force_directed.dart']!,
  builder: (_) => const _ForceDirectedExample(),
);

// 三种预设只调整边长、斥力和重力，保留用户选择的冷却系数与近似阈值。
enum _Preset {
  compact('紧凑', 60, 1200, 1.5),
  balanced('均衡', 100, 2000, 0.1),
  spread('舒展', 145, 5600, 0.05);

  const _Preset(this.label, this.linkDistance, this.repulsion, this.gravity);
  final String label;
  final double linkDistance;
  final double repulsion;
  final double gravity;
}

class _Settings {
  _Settings() {
    apply(_Preset.balanced);
  }

  late double linkDistance;
  late double repulsion;
  late double gravity;
  double coolingFactor = 0.95;
  double theta = 0.8;

  void apply(_Preset preset) {
    linkDistance = preset.linkDistance;
    repulsion = preset.repulsion;
    gravity = preset.gravity;
  }

  bool matches(_Preset p) => linkDistance == p.linkDistance && repulsion == p.repulsion && gravity == p.gravity;
}

class _PreviewLayout extends GraphForceDirectedLayout<String, double> {
  _PreviewLayout(g.Graph<String, double> graph)
    : super(nodeSizeFun: (node) => personSize(graph, node) * 0.75, maxFrameBudget: Duration.zero);

  var settings = _Settings();
  bool restart = true;
  double _autoZoom = 1;

  @override
  double get linkDistance => settings.linkDistance;
  @override
  double get repulsion => settings.repulsion;
  @override
  double get gravity => settings.gravity;
  @override
  double get coolingFactor => settings.coolingFactor;
  @override
  double get theta => settings.theta;

  @override
  ForceDirectData onBuildTickData(g.CoreMarkView view, GRectRuntime<String, double> layout) {
    // 仅初次运行、重播和重置时给出同一组圆周起点，调参时接着当前坐标模拟。
    if (restart) {
      restart = false;
      _autoZoom = 1;
      final origin = view.size.center(Offset.zero);
      final nodes = layout.unmodifiedVertices;
      for (var i = 0; i < nodes.length; i++) {
        final point = origin + Offset.fromDirection(i * 2 * pi / nodes.length, view.size.shortestSide * 0.36);
        layout[nodes[i]]
          ..x = point.dx
          ..y = point.dy;
      }
    }
    return super.onBuildTickData(view, layout);
  }

  @override
  g.HandleResult onTickLayout(
    g.CoreMarkView view,
    GRectRuntime<String, double> layout,
    int tickIndex,
    double deltaTime,
    ForceDirectData tickData,
  ) {
    // 每帧模拟四步，冷却后提前结束。
    const steps = 4;
    var result = g.HandleResult.continuance;
    for (var i = 0; i < steps; i++) {
      result = super.onTickLayout(view, layout, tickIndex * steps + i, deltaTime, tickData);
      if (result.isStopped) break;
    }

    // 边长或斥力较大时缩小视图。用户手动缩放后保留其视角。
    final camera = view.coord.worldCamera;
    if (camera == null || camera.x.zoom != _autoZoom) return result;
    final center = tickData.center;
    var zoom = 1.0;
    for (final vertex in layout.unmodifiedVertices) {
      final attr = layout[vertex];
      final margin = attr.r + 8;
      zoom = min(zoom, center.dx / ((attr.x - center.dx).abs() + margin));
      zoom = min(zoom, center.dy / ((attr.y - center.dy).abs() + margin));
    }
    if (zoom < _autoZoom || zoom > _autoZoom + 0.04 || result.isStopped) {
      camera.zoomAtView(zoom);
      _autoZoom = camera.x.zoom;
    }
    return result;
  }
}

class _ForceDirectedExample extends StatefulWidget {
  const _ForceDirectedExample();

  @override
  State<_ForceDirectedExample> createState() => _ForceDirectedExampleState();
}

class _ForceDirectedExampleState extends MiserablesForceState<_ForceDirectedExample> {
  _ForceDirectedExampleState() : super('force-directed');

  @override
  late final _PreviewLayout layout = _PreviewLayout(graph);

  @override
  void restart({required bool reset}) {
    if (reset) layout.settings = _Settings();
    layout.restart = true;
  }

  @override
  List<Widget> controls(bool compact) {
    final s = layout.settings;
    return [
      SegmentedButton<_Preset>(
        showSelectedIcon: false,
        style: compact ? forceModeStyle : forceModeStyle.copyWith(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
        segments: [for (final p in _Preset.values) ButtonSegment(value: p, label: Text(p.label))],
        emptySelectionAllowed: true,
        selected: _Preset.values.where(s.matches).toSet(),
        onSelectionChanged: (values) {
          if (values.isNotEmpty) change(() => s.apply(values.single));
        },
      ),
      forceSlider(
        '理想边长',
        s.linkDistance,
        (v) => change(() => s.linkDistance = v),
        min: 20,
        max: 180,
        digits: 0,
        compact: compact,
        hint: '相连节点之间的目标距离，单位为像素。',
      ),
      forceSlider(
        '斥力系数',
        s.repulsion,
        (v) => change(() => s.repulsion = v),
        max: 9000,
        digits: 0,
        compact: compact,
        hint: '越大，节点之间的距离越远。',
      ),
      forceSlider(
        '全局重力',
        s.gravity,
        (v) => change(() => s.gravity = v),
        max: 5,
        digits: 2,
        compact: compact,
        hint: '越大，节点越靠近画布中心。',
      ),
      forceSlider(
        '冷却系数',
        s.coolingFactor,
        (v) => change(() => s.coolingFactor = v),
        min: 0.8,
        max: 0.99,
        digits: 2,
        compact: compact,
        hint: '越接近 1，节点持续移动的时间越长。',
      ),
      forceSlider('近似阈值', s.theta, (v) => change(() => s.theta = v), max: 1.5, compact: compact, hint: '阈值越小，斥力计算越精确。'),
    ];
  }
}
