import 'dart:math' show sqrt;

import 'package:graviz/graviz.dart' as g;
import 'package:graviz_graph/graviz_graph.dart';
import 'package:material_ui/material_ui.dart';

import '../common.dart';
import '../force_controls.dart';

// 《悲惨世界》数据中 group 存放在节点的 weight 中。调参时保持每个群组的颜色不变。
const _colors = [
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

Size personSize(g.Graph<String, double> graph, g.Vertex<String> vertex) =>
    Size.square(10 + 4 * sqrt(graph.degreeOf(vertex.id).outDegree));

/// ForceDirected 与 ForceAtlas2 使用同一份人物数据和视觉编码，方便对照布局。
abstract class MiserablesForceState<T extends StatefulWidget> extends State<T> {
  MiserablesForceState(this._markId);

  final String _markId;
  GraphLayout<String, double, g.LayoutAttr, g.LayoutAttr> get layout;
  List<Widget> controls(bool compact);
  void restart({required bool reset});

  final graph = buildMiserablesGraph();
  late final _provider = ConstGraphDataProvider(graph);
  final _zoom = g.CoordZoomInteraction(enableY: true, allowLessOne: true);
  late final _option = g.ChartOption.custom(
    animation: g.AnimationSpec.none,
    padding: const EdgeInsets.all(14),
    legend: g.Legend.none,
    toolTip: null,
    interactions: [GNodeDragInteraction<String, double>(), _zoom, g.CoordPanInteraction(enableYDrag: true)],
    marks: [
      GraphMark<String, double>(
        id: _markId,
        clip: false,
        layout: layout,
        dataProvider: _provider,
        encoders: [
          g.keyOf((node) => node.id),
          g.styleOf(
            (node) =>
                g.PaintStyle(fillColor: _colors[node.weight.toInt()], strokeColor: Colors.white, strokeWidth: 1.5),
          ),
        ],
        edgeStyle: (edge) {
          final group = graph.vertexOf(edge.from).weight;
          if (group != graph.vertexOf(edge.to).weight) {
            return const g.PaintStyle.stroke(strokeColor: Color(0xAAB4C2D6), strokeWidth: 1);
          }
          return g.PaintStyle.stroke(strokeColor: _colors[group.toInt()].withValues(alpha: 0.32), strokeWidth: 1.2);
        },
      ),
    ],
  );

  void change(VoidCallback update) {
    setState(update);
    _option.requestLayout(_markId);
  }

  void _replay({required bool reset}) {
    _zoom.resetZoom();
    change(() => restart(reset: reset));
  }

  @override
  void dispose() {
    for (final interaction in _option.interactions) {
      interaction.dispose();
    }
    layout.dispose();
    _provider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ForceLayoutDemo(
    chart: g.Chart(_option),
    onReplay: () => _replay(reset: false),
    onReset: () => _replay(reset: true),
    legend: [
      const Text(
        '《悲惨世界》人物关系',
        style: TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF24364B)),
      ),
      Tooltip(
        message: '颜色代表群组，圆点越大，关联的人物越多。',
        child: Text('${graph.vertexCount} 个人物  ·  ${graph.edgeCount} 条关系', style: forceHintStyle),
      ),
    ],
    controls: controls,
  );
}
