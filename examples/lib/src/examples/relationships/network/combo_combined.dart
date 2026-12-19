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
      body: SafeArea(child: _ComboExample()),
    ),
  ),
);

final comboCombinedExample = ExampleItem.of(
  'Combo Combined 组合布局',
  'assets/previews/relationships/network/combo_combined.png',
  sourceCode: exampleSources['relationships/network/combo_combined.dart']!,
  builder: (_) => const _ComboExample(),
);

enum _Algorithm {
  grid('网格'),
  circular('环形'),
  concentric('同心圆'),
  force('力导向');

  const _Algorithm(this.label);
  final String label;
}

const _teams = {
  '研发': (color: Color(0xFF2874DE), layout: _Algorithm.grid, count: 9),
  '设计': (color: Color(0xFF8454D6), layout: _Algorithm.circular, count: 8),
  '产品': (color: Color(0xFF069D8C), layout: _Algorithm.concentric, count: 9),
  '运营': (color: Color(0xFFE87930), layout: _Algorithm.force, count: 8),
};

final _defaults = {for (final team in _teams.entries) team.key: team.value.layout};

void _setBridges(g.Graph<String, String> graph, bool visible) {
  for (final (a, b) in [('研发6', '设计5'), ('研发8', '产品8'), ('设计3', '运营2'), ('产品2', '运营8')]) {
    if (visible) {
      graph.addEdge(id: '$a-$b', fromVid: a, toVid: b);
    } else {
      graph.removeEdge('$a-$b');
    }
  }
}

// 用显式顶点绘制组框。成员的 data 保存所属团队，跨组边仍连接原来的成员。
g.Graph<String, String> _teamGraph(bool bridges) {
  final graph = g.Graph<String, String>();
  for (final team in _teams.keys) {
    graph.addVertex(team);
    for (var i = 1; i <= _teams[team]!.count; i++) {
      // 切换到同心圆布局时，将各组的 1 号成员放在圆心。
      graph.addVertex('$team$i', value: team, weight: i == 1 ? 1 : 0);
    }
  }

  void link(String team, int a, int b) =>
      graph.addEdge(id: '$team$a-$b', fromVid: '$team$a', toVid: '$team$b', value: team);

  for (var i = 1; i <= 9; i++) {
    if (i % 3 != 0) link('研发', i, i + 1);
    if (i <= 6) link('研发', i, i + 3);
    if (i > 1) link('产品', 1, i);
    if (i <= 8) link('设计', i, i % 8 + 1);
  }
  for (final (a, b) in [(1, 2), (1, 3), (1, 4), (2, 5), (3, 6), (4, 7), (4, 8), (5, 6)]) {
    link('运营', a, b);
  }
  if (bridges) _setBridges(graph, true);
  return graph;
}

class _TeamGraph extends StatefulWidget {
  const _TeamGraph({
    required super.key,
    required this.circular,
    required this.algorithms,
    required this.seed,
    required this.bridges,
    required this.padding,
    required this.diameter,
  });

  final bool circular;
  final Map<String, _Algorithm> algorithms;
  final int seed;
  final bool bridges;
  final double padding;
  final double diameter;

  @override
  State<_TeamGraph> createState() => _TeamGraphState();
}

class _TeamGraphState extends State<_TeamGraph> {
  late final _provider = ConstGraphDataProvider(_teamGraph(widget.bridges));

  GraphLayout<String, String, g.LayoutAttr, g.LayoutAttr> _outerLayout() => widget.circular
      ? GCircularLayout<String, String>(
          radius: const g.Num.fixed(186),
          startAngle: const g.Angle.degrees(-90),
          sort: (nodes) => {
            for (final v in nodes) v: const ['研发', '设计', '运营', '产品'].indexOf(v.id).toDouble(),
          },
        )
      : GraphGridLayout<String, String>(cols: 2, fullCanvas: false, nodeSpaceFun: (_) => 78);

  GraphLayout<String, String, g.LayoutAttr, g.LayoutAttr> _groupLayout(String id) => switch (widget.algorithms[id]!) {
    _Algorithm.grid => GraphGridLayout<String, String>(cols: 3, fullCanvas: false, nodeSpaceFun: (_) => 26),
    _Algorithm.circular => GCircularLayout<String, String>(
      radius: const g.Num.fixed(56),
      sort: (nodes) => {for (final (i, v) in nodes.indexed) v: i.toDouble()},
    ),
    _Algorithm.concentric => GConcentricLayout<String, String>(minRadiusGap: 30),
    _Algorithm.force => FruchtermanLayout<String, String>(
      width: 104,
      height: 104,
      gravity: 3,
      speed: 60,
      maxIterations: 180,
      seed: widget.seed,
    ),
  };

  late final _layout = ComboCombinedLayout<String, String>(
    isCombo: (node) => node.data == null,
    groupId: (node) => node.data,
    comboPaddingFun: (_) => widget.padding,
    nodeSizeFun: (_) => Size.square(widget.diameter),
    outerLayout: _outerLayout(),
    layout: _groupLayout,
  );

  late final _option = g.ChartOption.custom(
    animation: g.AnimationSpec.none,
    legend: g.Legend.none,
    toolTip: null,
    interactions: [g.CoordZoomInteraction(enableY: true, allowLessOne: true), g.CoordPanInteraction(enableYDrag: true)],
    marks: [
      GraphMark<String, String>(
        id: 'teams',
        layout: _layout,
        dataProvider: _provider,
        encoders: [
          g.keyOf((node) => node.id),
          g.shapeOf((node) => node.data == null ? g.ShapeSpec.rrect : g.ShapeSpec.circle),
          g.styleOf((node) {
            final color = _teams[node.data ?? node.id]!.color;
            return node.data == null
                ? g.PaintStyle(fillColor: color.withValues(alpha: .07), strokeColor: color.withValues(alpha: .42))
                : g.PaintStyle(fillColor: color, strokeColor: Colors.white, strokeWidth: 1.6);
          }),
        ],
        edgeStyle: (edge) => edge.data == null
            ? const g.PaintStyle.stroke(strokeColor: Color(0xFF98A8BE), strokeWidth: 1.8)
            : g.PaintStyle.stroke(strokeColor: _teams[edge.data]!.color.withValues(alpha: .5), strokeWidth: 1.8),
        label: g.DataLabel.fixed<g.Vertex<String>>(
          formatter: (node) => node.data == null ? null : node.id.substring(node.data!.length),
          position: g.LabelPosition.center,
          style: g.LabelStyle.text(
            color: Colors.white,
            fontSize: 12,
            fontFamily: 'NotoSansSC',
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ],
  );

  @override
  void didUpdateWidget(_TeamGraph oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 切换外层算法时保留组内坐标。重播只为使用力导向的组更换随机种子。
    var changed = widget.padding != oldWidget.padding || widget.diameter != oldWidget.diameter;
    if (widget.circular != oldWidget.circular) {
      _layout.replaceLayout(null, _outerLayout());
      changed = true;
    }
    for (final id in _teams.keys) {
      final algorithm = widget.algorithms[id]!;
      final replay = widget.seed != oldWidget.seed && algorithm == _Algorithm.force;
      if (algorithm == oldWidget.algorithms[id] && !replay) continue;
      _layout.replaceLayout(id, _groupLayout(id));
      changed = true;
    }
    if (widget.bridges != oldWidget.bridges) {
      // 保留成员对象和组内连线，切换跨组边时复用各组的布局结果。
      _setBridges(_provider.graph, widget.bridges);
      _provider.setData(_provider.graph.vertexIterator);
    } else if (changed) {
      _option.requestLayout('teams');
    }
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
  Widget build(BuildContext context) => g.Chart(_option);
}

class _ComboExample extends StatefulWidget {
  const _ComboExample();

  @override
  State<_ComboExample> createState() => _ComboExampleState();
}

class _ComboExampleState extends State<_ComboExample> {
  Map<String, _Algorithm> _algorithms = _defaults;
  bool _circular = false;
  bool _bridges = true;
  double _padding = 18;
  double _diameter = 26;
  int _seed = 7;
  int _resetCount = 0;

  bool get _hasForce => _algorithms.containsValue(_Algorithm.force);

  void _reset() => setState(() {
    // 即使只平移或缩放过画布，也要恢复初始视角和力布局的初始坐标。
    _resetCount++;
    _algorithms = _defaults;
    _circular = false;
    _bridges = true;
    _padding = 18;
    _diameter = 26;
    _seed = 7;
  });

  Widget _selector(String id) => Row(
    children: [
      Icon(Icons.circle, color: _teams[id]!.color, size: 10),
      const SizedBox(width: 8),
      Expanded(
        child: Text(id, style: const TextStyle(fontWeight: FontWeight.w500)),
      ),
      Container(
        width: 154,
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFFD3DDEB)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: DropdownButton<_Algorithm>(
          key: ValueKey('$id-布局'),
          value: _algorithms[id],
          isDense: true,
          isExpanded: true,
          underline: const SizedBox.shrink(),
          icon: const Icon(Icons.expand_more_rounded, size: 19),
          borderRadius: BorderRadius.circular(10),
          items: [
            for (final algorithm in _Algorithm.values)
              DropdownMenuItem(
                value: algorithm,
                child: Row(
                  children: [
                    Text(algorithm.label, style: const TextStyle(fontSize: 14)),
                    const SizedBox(width: 10),
                    Text(
                      algorithm == _Algorithm.force ? '动态' : '静态',
                      style: TextStyle(
                        fontSize: 12,
                        color: algorithm == _Algorithm.force ? const Color(0xFF1265DC) : const Color(0xFF75849A),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          onChanged: (value) {
            if (value == null || value == _algorithms[id]) return;
            setState(() => _algorithms = {..._algorithms, id: value});
          },
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => ForceLayoutDemo(
    chart: _TeamGraph(
      key: ValueKey(_resetCount),
      algorithms: _algorithms,
      circular: _circular,
      seed: _seed,
      bridges: _bridges,
      padding: _padding,
      diameter: _diameter,
    ),
    onReplay: _hasForce ? () => setState(() => _seed++) : null,
    onReset: _reset,
    legend: [
      for (final team in _teams.entries)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.circle, color: team.value.color, size: 11),
            const SizedBox(width: 5),
            Text(
              '${team.key} · ${_algorithms[team.key]!.label}',
              style: const TextStyle(fontSize: 13, color: Color(0xFF334155)),
            ),
          ],
        ),
    ],
    controls: (compact) => [
      SegmentedButton<bool>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: false, label: Text('外层网格')),
          ButtonSegment(value: true, label: Text('外层环形')),
        ],
        style: forceModeStyle,
        selected: {_circular},
        onSelectionChanged: (value) => setState(() => _circular = value.single),
      ),
      SizedBox(height: compact ? 6 : 16),
      for (final id in _teams.keys) _selector(id),
      if (!compact) const SizedBox(height: 6),
      const Text('切换一组的算法，其他组保留原有排列。', style: forceHintStyle),
      const Divider(height: 16, color: Color(0xFFE4EAF2)),
      forceSlider('组内边距', _padding, (v) => setState(() => _padding = v), min: 4, max: 22, digits: 0, compact: compact),
      forceSlider(
        '节点直径',
        _diameter,
        (v) => setState(() => _diameter = v),
        min: 18,
        max: 28,
        digits: 0,
        compact: compact,
      ),
      Material(
        type: MaterialType.transparency,
        child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('跨组连线', style: TextStyle(fontSize: 14)),
          value: _bridges,
          onChanged: (value) => setState(() => _bridges = value),
        ),
      ),
      Text(_hasForce ? '灰线连接不同团队的成员。重播只会重新排列使用力导向的团队。' : '灰线连接不同团队的成员。', style: forceHintStyle),
    ],
  );
}
