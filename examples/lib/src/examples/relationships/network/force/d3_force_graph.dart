import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:graviz/graviz.dart' as g;
import 'package:graviz_graph/graviz_graph.dart' as gg;

typedef D3ForceDataGraph = g.Graph<gg.GraphDataMap, gg.GraphDataMap>;
typedef D3ForceVertex = g.Vertex<gg.GraphDataMap>;
typedef D3ForceEdge = g.Edge<gg.GraphDataMap>;

enum D3ForceVariant {
  connected(600),
  disjoint(680),
  patents(600);

  final double height;

  const D3ForceVariant(this.height);

  double get legendHeight => this == patents ? 30 : 0;

  Size get size => Size(928, height + legendHeight);
}

Future<D3ForceDataGraph> loadD3ForceGraph(String asset) async {
  final source = await rootBundle.loadString(asset);
  if (asset.endsWith('.csv')) {
    return gg.graphFromCsv(
      source,
      vertexBuilder: gg.mapGraphDataBuilder,
      edgeBuilder: gg.mapGraphDataBuilder,
      directed: true,
    );
  }
  return gg.graphFromJson(source, vertexBuilder: gg.mapGraphDataBuilder, edgeBuilder: gg.mapGraphDataBuilder);
}

g.TooltipItem? _forceTooltipItem(g.Context context, g.MarkView view, g.MarkElement element, g.Tooltip tooltip) {
  if (element is! g.LeafElement || element.datum.origin is! D3ForceVertex) return null;
  final node = element.datum.origin as D3ForceVertex;
  return g.TooltipItem(
    title: node.id,
    desc: '',
    value: node.id,
    element: element,
    markIndex: element.datum.markIndex,
    shape: element.generateShapeType(),
    style: element.style,
    titleStyle: tooltip.getItemTitleStyle(context),
    descStyle: tooltip.getItemDescStyle(context),
  );
}

class D3ForceGraph extends StatefulWidget {
  final String asset;
  final D3ForceVariant variant;

  const D3ForceGraph({super.key, required this.asset, required this.variant});

  @override
  State<D3ForceGraph> createState() => _D3ForceGraphState();
}

class _D3ForceGraphState extends State<D3ForceGraph> {
  late Future<D3ForceDataGraph> _data = loadD3ForceGraph(widget.asset);

  @override
  void didUpdateWidget(covariant D3ForceGraph oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.asset != widget.asset) _data = loadD3ForceGraph(widget.asset);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<D3ForceDataGraph>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Center(child: Text('图数据加载失败'));
        final graph = snapshot.data;
        if (snapshot.connectionState != ConnectionState.done || graph == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return _ForceChart(key: ValueKey((widget.asset, widget.variant, graph)), graph: graph, variant: widget.variant);
      },
    );
  }
}

class _ForceChart extends StatefulWidget {
  final D3ForceDataGraph graph;
  final D3ForceVariant variant;

  const _ForceChart({super.key, required this.graph, required this.variant});

  @override
  State<_ForceChart> createState() => _ForceChartState();
}

class _ForceChartState extends State<_ForceChart> {
  late final _layout = D3ForceLayout(widget.graph, widget.variant);
  late final _provider = gg.ConstGraphDataProvider(widget.graph);
  late final _option = g.ChartOption(
    coord: [g.CustomCoord(id: 'force')],
    marks: [
      gg.GraphMark<gg.GraphDataMap, gg.GraphDataMap>(
        coordId: 'force',
        layout: _layout,
        dataProvider: _provider,
        backgroundColor: Colors.white,
        edgeStyle: _layout.edgeStyle,
        encoders: [
          g.Encoder.of(dim: g.Dim.index, accessor: (node, _) => node.id),
          g.Encoder.of(
            dim: g.Dim.style,
            accessor: (node, _) => g.PaintStyle(
              fillColor: _layout.isPatents ? Colors.black : _layout.colorOf(node),
              strokeColor: Colors.white,
              strokeWidth: 1.5,
            ),
          ),
        ],
        label: _layout.isPatents
            ? g.DataLabel(
                text: (element) {
                  if (element is! g.LeafElement) return null;
                  final vertex = element.datum.origin as D3ForceVertex;
                  return g.LabelData([g.LabelItem(vertex.id)]);
                },
                position: (_) => g.LabelPosition.centerRight,
                offset: (_) => const Offset(4, 0),
                style: (_) => const g.LabelStyle(
                  textStyle: TextStyle(color: Colors.black, fontSize: 12, fontFamily: 'NotoSansSC'),
                ),
              )
            : null,
      ),
    ],
    toolTip: const g.Tooltip(
      item: g.CallbackTooltipItemSpec(_forceTooltipItem),
      transitionDuration: Duration.zero,
      minWidth: 0,
      maxWidth: 300,
      maxHeight: 100,
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: Color(0xEE202124), borderRadius: BorderRadius.all(Radius.circular(4))),
      itemTitleStyle: TextStyle(color: Colors.white, fontSize: 14),
      itemDescStyle: TextStyle(color: Colors.white, fontSize: 14),
    ),
    interactions: [gg.GNodeDragInteraction(), g.TooltipInteraction()],
  );

  @override
  void dispose() {
    if (_layout._initialized) {
      for (final interaction in _option.interactions) {
        interaction.dispose();
      }
    }
    _layout.dispose();
    _provider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.variant.size;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: FittedBox(
          fit: BoxFit.contain,
          child: SizedBox.fromSize(
            size: size,
            child: Stack(
              children: [
                Positioned.fill(top: widget.variant.legendHeight, child: g.Chart(_option)),
                if (_layout.isPatents)
                  Positioned(
                    top: 0,
                    left: 10,
                    child: IgnorePointer(
                      child: Row(
                        children: [
                          for (final type in _layout.types)
                            SizedBox(
                              width: 140,
                              child: Row(
                                children: [
                                  ColoredBox(
                                    color: _layout.typeColor(type),
                                    child: const SizedBox(width: 15, height: 15),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(type, style: const TextStyle(fontSize: 12)),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// 力模拟与拖拽复用框架，仅为专利关系保留弧线箭头
class D3ForceLayout extends gg.GraphForceLayout<gg.GraphDataMap, gg.GraphDataMap> {
  final D3ForceDataGraph graph;
  final D3ForceVariant variant;
  bool _initialized = false;
  late final groups = graph.vertexIterator.map((node) => node.data?['group']).toSet().toList();
  late final types = graph.edgeIterator.map((edge) => edge.data?['type'] as String).toSet().toList();

  D3ForceLayout(this.graph, this.variant)
    : super(
        [
          gg.LinkForce(),
          gg.ManyBodyForce(strengthFun: (_, _, _) => variant == D3ForceVariant.patents ? -400 : -30),
          if (variant == D3ForceVariant.connected)
            gg.CenterForce()
          else ...[
            gg.XForce(xFun: (_, _, _) => 0),
            gg.YForce(yFun: (_, _, _) => 0),
          ],
        ],
        velocityDecay: 0.4,
        maxFrameBudget: Duration.zero,
        nodeSizeFun: (_) => Size.square(variant == D3ForceVariant.patents ? 8 : 10),
      );

  bool get isPatents => variant == D3ForceVariant.patents;

  @override
  gg.GraphLayoutRuntime<gg.GraphDataMap, gg.GraphDataMap, gg.GForceVertexAttr, gg.GForceEdgeAttr> invert(
    context,
    mark,
    data,
    nodeList,
    oldDR,
  ) {
    final runtime = super.invert(context, mark, data, nodeList, oldDR);
    _initialized = true;
    if (isPatents) {
      for (final edge in data.edgeIterator) {
        final previous = runtime.edgeMap[edge]!;
        final attr = buildEdgeAttr(edge);
        previous.dispose();
        runtime.edgeMap[edge] = _PatentEdgeElement(context, mark, edge, this)..attr = attr;
      }
    }
    return runtime;
  }

  Color colorOf(D3ForceVertex node) => g.Palette.schemeCategory10[groups.indexOf(node.data?['group']) % 10];

  Color typeColor(String type) => g.Palette.schemeCategory10[types.indexOf(type) % 10];

  g.PaintStyle edgeStyle(D3ForceEdge edge) => g.PaintStyle.stroke(
    strokeWidth: isPatents ? 1.5 : math.sqrt(edge.weight.toDouble()),
    strokeColor: isPatents ? typeColor(edge.data!['type'] as String) : const Color(0xFF999999).withValues(alpha: 0.6),
  );
}

// 连线使用图表元素与内置 Shape，位置始终来自同一份图布局
class _PatentEdgeElement extends g.MarkElement {
  @override
  final g.Mark mark;
  final D3ForceEdge edge;
  final D3ForceLayout layout;

  _PatentEdgeElement(super.context, this.mark, this.edge, this.layout);

  @override
  String get id => edge.id;

  @override
  g.TooltipItem? buildTooltipItem(g.MarkView view, g.Tooltip toolTip) => null;

  @override
  g.PaintStyle onSyncStyle() => layout.edgeStyle(edge);

  @override
  g.Shape onSyncShape(g.MarkView view, {List<double>? dash, g.ShapeSpec? type, g.LineStyle? lineStyle}) {
    final graphView = view as gg.GraphView<gg.GraphDataMap, gg.GraphDataMap>;
    final runtime = graphView.renderData!;
    final source = graphView.graphLayout.nodeDragPosition(runtime, runtime.data.vertexOf(edge.from));
    final target = graphView.graphLayout.nodeDragPosition(runtime, runtime.data.vertexOf(edge.to));
    if (source == null || target == null || (target - source).distance < 0.01) {
      return g.EmptyShape();
    }
    // 沿弧线切向绘制箭头，并为目标节点留出间距
    final distance = (target - source).distance;
    final path = Path()
      ..moveTo(source.dx, source.dy)
      ..arcToPoint(target, radius: Radius.circular(distance));
    final metric = path.computeMetrics().first;
    final tangent = metric.getTangentForOffset(math.max(0, metric.length - 6))!;
    final direction = tangent.vector;
    final normal = Offset(-direction.dy, direction.dx);
    final tip = tangent.position;
    final a = tip - direction * 9 + normal * 4.5;
    final b = tip - direction * 9 - normal * 4.5;
    path
      ..moveTo(a.dx, a.dy)
      ..lineTo(tip.dx, tip.dy)
      ..lineTo(b.dx, b.dy);
    return g.PathShape(path, false);
  }
}
