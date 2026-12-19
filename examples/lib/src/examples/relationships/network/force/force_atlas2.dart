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
      body: SafeArea(child: _ForceAtlas2Example()),
    ),
  ),
);

final forceAtlas2Example = ExampleItem.of(
  'ForceAtlas2 布局',
  'assets/previews/relationships/network/force/force_atlas2.png',
  sourceCode: exampleSources['relationships/network/force/force_atlas2.dart']!,
  builder: (_) => const _ForceAtlas2Example(),
);

enum _Attraction { linear, linLog, dissuadeHubs }

class _Settings {
  _Attraction attraction = _Attraction.linear;
  double scalingRatio = 20;
  double gravity = 1;
  double speed = 0.1;
  double jitterTolerance = 0.1;
  double maxDisplacement = 10;
  bool preventOverlap = true;
}

typedef _Runtime = GraphLayoutRuntime<String, double, FALayoutAttr, g.LineLayoutAttr>;

// 在 LinLog 等分布较散的模式下，缩放画面时保留可辨认的圆点，模拟仍用原始尺寸。
class _PersonAttr extends FALayoutAttr {
  _PersonAttr({required super.id, required super.size});

  @override
  g.RectBoundary createBoundary(g.MarkView view) {
    final bounds = super.createBoundary(view);
    final minSize = size.width * 0.55;
    if (bounds.width >= minSize) return bounds;
    return g.RectBoundary.fromCenter(center: bounds.center, width: minSize, height: minSize);
  }

  @override
  bool updateShapePosition(g.MarkView view, g.MarkElement element) {
    final shape = element.shape;
    if (shape is! g.CircleShape) return false;
    final bounds = createBoundary(view);
    shape.updateGeometry(bounds.center, bounds.width / 2);
    return true;
  }
}

class _PreviewLayout extends ForceAtlas2Layout<String, double> {
  _PreviewLayout(this.graph) : super(maxFrameBudget: Duration.zero);

  final g.Graph<String, double> graph;

  @override
  FALayoutAttr buildVertexAttr(ele, g.Vertex<String> vertex) =>
      _PersonAttr(id: vertex.id, size: personSize(graph, vertex));

  var settings = _Settings();
  bool restart = false;

  @override
  double get scalingRatio => settings.scalingRatio;
  @override
  double get gravity => settings.gravity;
  @override
  double get speed => settings.speed;
  @override
  double get jitterTolerance => settings.jitterTolerance;
  @override
  double get maxDisplacement => settings.maxDisplacement;
  @override
  bool get preventOverlap => settings.preventOverlap;
  @override
  bool get useLinLogMode => settings.attraction == _Attraction.linLog;
  @override
  bool get dissuadeHubs => settings.attraction == _Attraction.dissuadeHubs;

  @override
  Size onBuildTickData(g.CoreMarkView view, _Runtime layout) {
    // 调参沿用已有坐标，只有重播和重置会从相同的初始位置出发。
    if (restart) {
      restart = false;
      for (final entry in layout.vertexNodeMap.entries) {
        layout[entry.key] = buildVertexAttr(entry.value, entry.key);
      }
    }
    return super.onBuildTickData(view, layout);
  }

  @override
  g.HandleResult onTickLayout(g.CoreMarkView view, _Runtime layout, int tickIndex, double deltaTime, Size tickData) {
    // 每帧推进四步，保留算法的停止条件，让不同设备上的演示节奏一致。
    const steps = 4;
    for (var i = 0; i < steps; i++) {
      final result = super.onTickLayout(view, layout, tickIndex * steps + i, deltaTime, tickData);
      if (result.isStopped) return result;
    }
    return g.HandleResult.continuance;
  }
}

class _ForceAtlas2Example extends StatefulWidget {
  const _ForceAtlas2Example();

  @override
  State<_ForceAtlas2Example> createState() => _ForceAtlas2ExampleState();
}

class _ForceAtlas2ExampleState extends MiserablesForceState<_ForceAtlas2Example> {
  _ForceAtlas2ExampleState() : super('force-atlas2');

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
      SegmentedButton<_Attraction>(
        showSelectedIcon: false,
        style: forceModeStyle.copyWith(padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 4))),
        segments: const [
          ButtonSegment(value: _Attraction.linear, label: Text('线性'), tooltip: '距离越远，相连节点间的引力越大'),
          ButtonSegment(value: _Attraction.linLog, label: Text('LinLog'), tooltip: '减弱远距离吸引，突出群组结构'),
          ButtonSegment(value: _Attraction.dissuadeHubs, label: Text('抑制枢纽'), tooltip: '减弱连接较多的节点受到的吸引'),
        ],
        selected: {s.attraction},
        onSelectionChanged: (values) => change(() => s.attraction = values.single),
      ),
      forceSlider(
        '斥力系数',
        s.scalingRatio,
        (v) => change(() => s.scalingRatio = v),
        min: 1,
        max: 80,
        digits: 0,
        compact: compact,
        hint: '越大，节点之间的距离越远。',
      ),
      forceSlider(
        '全局重力',
        s.gravity,
        (v) => change(() => s.gravity = v),
        max: 10,
        compact: compact,
        hint: '越大，节点越靠近画布中心。',
      ),
      forceSlider(
        '速度',
        s.speed,
        (v) => change(() => s.speed = v),
        max: 0.5,
        digits: 2,
        compact: compact,
        hint: '控制节点移动速度，设为 0 暂停。',
      ),
      forceSlider(
        '抖动容忍度',
        s.jitterTolerance,
        (v) => change(() => s.jitterTolerance = v),
        min: 0.01,
        max: 0.5,
        digits: 2,
        compact: compact,
      ),
      forceSlider(
        '最大位移',
        s.maxDisplacement,
        (v) => change(() => s.maxDisplacement = v),
        min: 1,
        max: 24,
        digits: 0,
        compact: compact,
      ),
      Row(
        children: [
          const Text(
            '防止重叠',
            style: TextStyle(fontWeight: FontWeight.w500, color: Color(0xFF24364B)),
          ),
          const Spacer(),
          Switch(value: s.preventOverlap, onChanged: (v) => change(() => s.preventOverlap = v)),
        ],
      ),
    ];
  }
}
