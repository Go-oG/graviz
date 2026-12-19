import 'dart:math' show max, min, pi, sin;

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
      body: SafeArea(child: _RadialExample()),
    ),
  ),
);

final radialLayoutExample = ExampleItem.of(
  '径向布局',
  'assets/previews/relationships/network/radial.png',
  sourceCode: exampleSources['relationships/network/radial.dart']!,
  builder: (_) => const _RadialExample(),
);

const _initial = 'Eponine';
const _colors = [
  Color(0xFFEC6343), // 焦点
  Color(0xFF2765DF),
  Color(0xFF009C94),
  Color(0xFF8860D9),
  Color(0xFFE39924),
  Color(0xFFD5568E),
];

class _RadialExample extends StatefulWidget {
  const _RadialExample();

  @override
  State<_RadialExample> createState() => _RadialExampleState();
}

class _RadialExampleState extends State<_RadialExample> {
  final _graph = buildMiserablesGraph();
  final _zoom = TransformationController();
  late final _people = _graph.vertexIterator.map((v) => v.id).toList()..sort();
  var _focus = _initial;
  var _links = true;

  // 与径向布局使用同一套无权距离。原始边权表示人物共同出现的次数。
  late final _neighbors = graphAdjacency(_graph, GTraversalDir.both);
  late Map<String, int> _hops = _distances(_initial);

  Map<String, int> _distances(String focus) {
    final levels = {focus: 0};
    final queue = [focus];
    for (var i = 0; i < queue.length; i++) {
      final id = queue[i];
      for (final (next, _) in _neighbors[id]!) {
        if (levels.containsKey(next)) continue;
        levels[next] = levels[id]! + 1;
        queue.add(next);
      }
    }
    return levels;
  }

  void _select(String id, {bool reset = false}) {
    if (!reset && _focus == id) return;
    _zoom.value = Matrix4.identity();
    setState(() {
      if (reset) _links = true;
      _focus = id;
      _hops = _distances(id);
    });
  }

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final counts = <int, int>{};
    for (final hop in _hops.values) {
      counts[hop] = (counts[hop] ?? 0) + 1;
    }
    final network = _Network(
      key: ValueKey((_focus, _links)),
      graph: _graph,
      focus: _focus,
      links: _links,
      onSelect: _select,
      hops: _hops,
      counts: counts,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 740;
        return Flex(
          direction: wide ? Axis.horizontal : Axis.vertical,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: InteractiveViewer(transformationController: _zoom, maxScale: 4, child: network),
            ),
            SizedBox(
              width: wide ? 284 : null,
              height: wide ? null : min(196, constraints.maxHeight * .42),
              child: _panel(counts, wide),
            ),
          ],
        );
      },
    );
  }

  Widget _panel(Map<int, int> counts, bool wide) {
    final selector = DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: _focus,
        isExpanded: true,
        menuMaxHeight: 350,
        icon: const Icon(Icons.expand_more_rounded),
        style: const TextStyle(
          fontFamily: 'NotoSansSC',
          fontWeight: FontWeight.w600,
          color: Color(0xFF192D49),
          fontSize: 16,
        ),
        items: [
          for (final name in _people)
            DropdownMenuItem(
              value: name,
              child: Text(name, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (id) {
          if (id != null) _select(id);
        },
      ),
    );
    final focus = Row(
      children: [
        Icon(Icons.circle, size: 15, color: _colors.first),
        const SizedBox(width: 8),
        Expanded(child: selector),
        IconButton(
          tooltip: '重置',
          icon: const Icon(Icons.restart_alt_rounded, size: 21),
          onPressed: () => _select(_initial, reset: true),
        ),
      ],
    );
    final links = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('显示连线', style: TextStyle(fontSize: 13, color: Color(0xFF465978))),
        const SizedBox(width: 8),
        Switch.adaptive(
          value: _links,
          activeTrackColor: _colors[1],
          onChanged: (value) => setState(() => _links = value),
        ),
      ],
    );
    return Container(
      decoration: BoxDecoration(color: const Color(0xFFF7F9FD), borderRadius: BorderRadius.circular(16)),
      child: ListView(
        padding: EdgeInsets.symmetric(horizontal: wide ? 22 : 12, vertical: wide ? 26 : 8),
        children: [
          if (wide) ...[
            const Text(
              '《悲惨世界》人物关系',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: Color(0xFF142943)),
            ),
            const SizedBox(height: 6),
            Text('${_graph.vertexCount} 个人物  ·  ${_graph.edgeCount} 条关系', style: _muted),
            const SizedBox(height: 30),
            const Text('焦点人物', style: _muted),
          ] else
            Row(
              children: [
                const Expanded(
                  child: Text(
                    '《悲惨世界》人物关系',
                    style: TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF142943)),
                  ),
                ),
                Text('${_graph.vertexCount} 人', style: _muted),
              ],
            ),
          focus,
          if (wide) ...[
            const Text('点击图中节点，或从列表选择人物。', style: _muted),
            const SizedBox(height: 22),
            const Divider(color: Color(0xFFDFE6F1)),
            const SizedBox(height: 16),
            const Row(
              children: [
                Text('与焦点的距离', style: _muted),
                Spacer(),
                Text('人数', style: _muted),
              ],
            ),
          ],
          Padding(
            padding: EdgeInsets.symmetric(vertical: wide ? 10 : 4),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: wide ? 0 : 6,
              children: [for (var i = 1; i < counts.length; i++) _level(i, counts[i]!, wide)],
            ),
          ),
          if (wide) ...[
            const Text('每向外一圈，到焦点的最短路径就多经过一条连线。', style: _muted),
            const SizedBox(height: 22),
            const Divider(color: Color(0xFFDFE6F1)),
            links,
          ] else
            Row(
              children: [
                const Expanded(child: Text('点击节点切换焦点', style: _muted)),
                links,
              ],
            ),
        ],
      ),
    );
  }

  static const _muted = TextStyle(color: Color(0xFF586D88), fontSize: 13, height: 1.6);

  Widget _level(int hop, int count, bool wide) => SizedBox(
    height: wide ? 42 : 22,
    child: Row(
      mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
      children: [
        Icon(Icons.circle, color: _colors[hop], size: 11),
        const SizedBox(width: 5),
        Text('$hop 跳', style: _muted),
        if (wide)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: LinearProgressIndicator(
                value: count / (_graph.vertexCount - 1),
                minHeight: 6,
                color: _colors[hop],
                backgroundColor: const Color(0xFFE6EBF4),
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        SizedBox(
          width: 24,
          child: Text(
            '$count',
            textAlign: TextAlign.end,
            style: const TextStyle(color: Color(0xFF1D3351), fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

class _Network extends StatefulWidget {
  final g.Graph<String, double> graph;
  final String focus;
  final bool links;
  final ValueChanged<String> onSelect;
  final Map<String, int> hops;
  final Map<int, int> counts;

  const _Network({
    super.key,
    required this.graph,
    required this.focus,
    required this.links,
    required this.onSelect,
    required this.hops,
    required this.counts,
  });

  @override
  State<_Network> createState() => _NetworkState();
}

class _NetworkState extends State<_Network> {
  // 图表与参考圆共用坐标系，缩放时节点仍能对齐各自的圆环。
  static const _size = 640.0;
  late final _gap = (_size / 2 - 26) / (widget.counts.length - 1);
  late final _provider = ConstGraphDataProvider(widget.graph);
  // 根据每圈人数分配弦长。人物较多时缩小节点，较少时留出更多间距。
  double _chord(int level) {
    final n = widget.counts[level]!;
    return n < 2 ? double.infinity : 2 * level * _gap * sin(pi / n);
  }

  double _diameter(int level) => level == 0 ? 48 : min(30.0 - 2 * level, _chord(level) - 3);

  late final _layout = GRadialLayout<String, double>(
    focusNode: widget.focus,
    unitRadius: _gap,
    strictRadial: true,
    preventOverlap: true,
    maxIterations: 300,
    nodeSizeFun: (node) => Size.square(_diameter(widget.hops[node.id]!)),
    nodeSpaceFun: (node) {
      final level = widget.hops[node.id]!;
      return max(3, min(62, .95 * _chord(level) - _diameter(level)));
    },
  );
  late final _option = g.ChartOption.custom(
    animation: g.AnimationSpec.none,
    legend: g.Legend.none,
    theme: g.ChartTheme.light.copyWith(background: Colors.transparent),
    interactions: [
      _SelectPerson(widget.onSelect),
      g.TooltipInteraction(events: const [g.TriggerEvent.hover]),
    ],
    marks: [
      GraphMark<String, double>(
        layout: _layout,
        dataProvider: _provider,
        encoders: [
          g.keyOf((v) => v.id),
          g.styleOf(
            (v) => g.PaintStyle(fillColor: _colors[widget.hops[v.id]!], strokeColor: Colors.white, strokeWidth: 2),
          ),
        ],
        drawEdge: widget.links,
        tooltip: g.Tooltip(
          item: g.TooltipItemSpec.format<g.Vertex<String>>(
            title: (node) => node.id,
            value: (node) => node.id == widget.focus ? '焦点人物' : '${widget.hops[node.id]} 跳',
          ),
        ),
        edgeStyle: (e) => e.from == widget.focus || e.to == widget.focus
            ? const g.PaintStyle.stroke(strokeColor: Color(0x991E64DD), strokeWidth: 2)
            : const g.PaintStyle.stroke(strokeColor: Color(0x50557096), strokeWidth: 1.1),
        label: g.DataLabel.fixed<g.Vertex<String>>(
          formatter: (v) => v.id == widget.focus ? v.id[0] : null,
          position: g.LabelPosition.center,
          style: g.LabelStyle.text(
            color: Colors.white,
            fontFamily: 'NotoSansSC',
            fontSize: 22,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ],
  );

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
  Widget build(BuildContext context) => FittedBox(
    child: SizedBox.square(
      dimension: _size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          for (var i = widget.counts.length - 1; i > 0; i--)
            Container(
              width: 2 * i * _gap,
              height: 2 * i * _gap,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: _colors[i].withValues(alpha: .25), width: 1.4),
                color: _colors[i].withValues(alpha: .018),
              ),
            ),
          Positioned.fill(child: g.Chart(_option)),
        ],
      ),
    ),
  );
}

class _SelectPerson extends GraphInteraction<String, double> {
  final ValueChanged<String> select;

  _SelectPerson(this.select) : super(events: const [g.TriggerEvent.tap]);

  @override
  void onTap(g.Context c, g.GestureEvent event) {
    final hit = hitNode(c, event.position);
    if (hit != null) select(hit.node.id);
  }
}
