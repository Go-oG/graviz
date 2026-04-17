import '../../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Animation, Element;
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

import '../../source_code.g.dart';
import '../network/common.dart';

const _categoryColors = <Color>[
  Color(0xff1f77b4),
  Color(0xffff7f0e),
  Color(0xff2ca02c),
  Color(0xffd62728),
  Color(0xff9467bd),
  Color(0xff8c564b),
  Color(0xffe377c2),
  Color(0xff7f7f7f),
  Color(0xffbcbd22),
  Color(0xff17becf),
];

enum _NodeAlign {
  left('左对齐', SankeyLeftAlign()),
  right('右对齐', SankeyRightAlign()),
  center('居中', SankeyCenterAlign()),
  justify('两端对齐', SankeyJustifyAlign());

  final String label;
  final SankeyAlign alignment;

  const _NodeAlign(this.label, this.alignment);
}

enum _LinkColorMode { staticColor, sourceTarget, source, target }

const _linkColorLabels = <_LinkColorMode, String>{
  _LinkColorMode.staticColor: '静态',
  _LinkColorMode.sourceTarget: '源 → 目标渐变',
  _LinkColorMode.source: '源节点',
  _LinkColorMode.target: '目标节点',
};

// 迁移自 Mike Bostock 的 https://observablehq.com/@d3/sankey/2
final sankeyOptionsExample = ExampleItem.of(
  '桑基图',
  'assets/previews/relationships/flow/sankey.png',
  sourceCode: exampleSources['relationships/flow/sankey.dart']!,
  builder: (_) => const _SankeyOptions(),
);

class _SankeyOptions extends StatefulWidget {
  const _SankeyOptions();

  @override
  State<_SankeyOptions> createState() => _SankeyOptionsState();
}

class _SankeyOptionsState extends State<_SankeyOptions> {
  static const _markId = 'sankey';

  late final Graph<String, double> _graph = buildEnergyGraph();
  late final Map<String, Color> _colors = _buildCategoryColors(_graph);
  late final _provider = ConstGraphDataProvider(_graph);
  late final _layout = SankeyLayout<String, double>(align: _align.alignment, nodeWidth: const Num.fixed(15), nodeGap: 10);

  _NodeAlign _align = _NodeAlign.justify;
  _LinkColorMode _linkColor = _LinkColorMode.sourceTarget;
  late final _option = _buildOption();

  @override
  void dispose() {
    _provider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Wrap(
            spacing: 28,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _buildControl(
                label: '连线颜色',
                child: DropdownButton<_LinkColorMode>(
                  value: _linkColor,
                  isDense: true,
                  style: const TextStyle(fontSize: 12, color: Color(0xff333333), fontFamily: 'NotoSansSC'),
                  items: [for (final entry in _linkColorLabels.entries) DropdownMenuItem(value: entry.key, child: Text(entry.value))],
                  onChanged: (value) {
                    if (value == null || value == _linkColor) return;
                    setState(() {
                      _linkColor = value;
                    });
                    _option.requestLayout(_markId);
                  },
                ),
              ),
              _buildControl(
                label: '节点对齐',
                child: DropdownButton<_NodeAlign>(
                  value: _align,
                  isDense: true,
                  style: const TextStyle(fontSize: 12, color: Color(0xff333333), fontFamily: 'NotoSansSC'),
                  items: [for (final align in _NodeAlign.values) DropdownMenuItem(value: align, child: Text(align.label))],
                  onChanged: (value) {
                    if (value == null || value == _align) return;
                    setState(() {
                      _align = value;
                      _layout.align = value.alignment;
                      _option.requestLayout(_markId);
                    });
                  },
                ),
              ),
            ],
          ),
        ),
        Expanded(child: Chart(_option)),
      ],
    );
  }

  Widget _buildControl({required String label, required Widget child}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Color(0xff667085))),
        const SizedBox(width: 6),
        child,
      ],
    );
  }

  ChartOption _buildOption() {
    return ChartOption(
      marks: [
        GraphMark<String, double>(
          id: _markId,
          layout: _layout,
          dataProvider: _provider,
          animation: const AnimationSpec(
            update: AnimData(animation: MorphAnimation(), duration: Duration(milliseconds: 650), curve: Curves.easeInOutCubic),
          ),
          edgeStyle: _edgeStyle,
          label: _nodeLabel,
          encoders: [
            Encoder.of(dim: Dim.animationKey, accessor: (vertex, _) => vertex.id),
            Encoder.of(
              dim: Dim.style,
              accessor: (vertex, _) => PaintStyle(fillColor: _colorOf(vertex.id), strokeColor: const Color(0xff000000), strokeWidth: 1),
            ),
          ],
        ),
      ],
      coord: [CustomCoord()],
      legend: const Legend(show: false),
      toolTip: null,
      interactions: const [],
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
    );
  }

  PaintStyle _edgeStyle(Edge<double> edge) {
    final sourceColor = _colorOf(edge.from);
    final targetColor = _colorOf(edge.to);
    return switch (_linkColor) {
      _LinkColorMode.staticColor => const PaintStyle.fill(fillColor: Color(0x80aaaaaa)),
      _LinkColorMode.source => PaintStyle.fill(fillColor: sourceColor.withValues(alpha: 0.5)),
      _LinkColorMode.target => PaintStyle.fill(fillColor: targetColor.withValues(alpha: 0.5)),
      _LinkColorMode.sourceTarget => PaintStyle.fill(
        fillGradient: LinearGradient(colors: [sourceColor.withValues(alpha: 0.5), targetColor.withValues(alpha: 0.5)]),
      ),
    };
  }

  Color _colorOf(String nodeName) {
    return _colors[_categoryOf(nodeName)] ?? const Color(0xff7f7f7f);
  }
}

String _categoryOf(String nodeName) => nodeName.split(' ').first;

Map<String, Color> _buildCategoryColors(Graph<String, double> graph) {
  final categories = <String>[];
  for (final vertex in graph.vertexIterator) {
    final category = _categoryOf(vertex.id);
    if (!categories.contains(category)) {
      categories.add(category);
    }
  }
  return {for (var index = 0; index < categories.length; index++) categories[index]: _categoryColors[index % _categoryColors.length]};
}

bool _labelOnRight(MarkElement element) {
  final width = element.coord?.width ?? 0;
  return width > 0 && _nodeBounds(element).center.dx < width / 2;
}

Rect _nodeBounds(MarkElement element) => element.shape.morphState?.path.getBounds() ?? element.shape.boundary.asRect;

Offset _nodeLabelOffset(MarkElement element) {
  final bounds = element.shape.boundary.asRect;
  final animatedBounds = _nodeBounds(element);
  return _labelOnRight(element)
      ? animatedBounds.centerRight - bounds.centerRight + const Offset(6, 0)
      : animatedBounds.centerLeft - bounds.centerLeft + const Offset(-6, 0);
}

final _nodeLabel = DataLabel(
  text: (element) {
    if (element is! LeafElement) {
      return null;
    }
    final origin = element.datum.origin;
    if (origin is! Vertex) {
      return null;
    }
    return LabelData([LabelItem(origin.id)]);
  },
  position: (element) => _labelOnRight(element) ? LabelPosition.centerRight : LabelPosition.centerLeft,
  offset: _nodeLabelOffset,
  style: (_) => const LabelStyle(
    textStyle: TextStyle(color: Color(0xff000000), fontSize: 10, fontFamily: 'NotoSansSC'),
    maxLines: 1,
    direction: AxisDir.horizontal,
  ),
);
