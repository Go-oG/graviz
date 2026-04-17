import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:graviz/graviz.dart' hide Stack;
import 'package:graviz_graph/graviz_graph.dart';

// 弦布局与带状路径移植自 d3-chord
// https://github.com/d3/d3-chord
// 许可证见 assets/data/networks/LICENSE-D3-chord.txt
enum D3ChordVariant {
  brands(928, 394, 404, 10),
  hair(640, 270, 290, 20),
  debt(1080, 520, 526, 12),
  dependencies(1080, 450, 460, 10);

  final double size;
  final double innerRadius;
  final double outerRadius;
  final double gap;

  const D3ChordVariant(this.size, this.innerRadius, this.outerRadius, this.gap);

  bool get directed => this == debt || this == dependencies;

  String formatValue(double value) => switch (this) {
    brands => '${(value * 100).toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '')}%',
    debt => '${value.toStringAsFixed(0)}B',
    _ =>
      value
          .toStringAsFixed(0)
          .replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (match) => '${match[1]},'),
  };
}

class D3ChordData {
  final List<String> names;
  final List<Color> colors;
  final List<List<double>> matrix;

  const D3ChordData({required this.names, required this.colors, required this.matrix});

  static Future<D3ChordData> loadMatrix(String assetPath) async {
    final json = jsonDecode(await rootBundle.loadString(assetPath)) as Map<String, dynamic>;
    return D3ChordData(
      names: (json['names'] as List).cast<String>(),
      colors: [
        for (final color in json['colors'] as List)
          Color(0xFF000000 | int.parse((color as String).substring(1), radix: 16)),
      ],
      matrix: [
        for (final row in json['matrix'] as List)
          [for (final value in row as List) (value as num).toDouble()],
      ],
    );
  }

  static Future<D3ChordData> loadLinks(
    String assetPath, {
    required List<Color> Function(int count) colors,
    bool sortNames = false,
  }) async {
    final csv = await rootBundle.loadString(assetPath);
    final graph = await graphFromCsv<Never, Never>(
      csv,
      vertexBuilder: (_) => null,
      edgeBuilder: (_) => null,
      directed: true,
      allowSelfLoop: true,
    );
    return D3ChordData.fromLinks(
      [
        for (final edge in graph.edgeIterator)
          (source: edge.from, target: edge.to, value: edge.weight),
      ],
      colors: colors,
      sortNames: sortNames,
    );
  }

  factory D3ChordData.fromLinks(
    List<({String source, String target, double value})> links, {
    required List<Color> Function(int count) colors,
    bool sortNames = false,
  }) {
    final names = {
      for (final link in links) ...[link.source, link.target],
    }.toList();
    if (sortNames) names.sort();
    final index = {for (var i = 0; i < names.length; i++) names[i]: i};
    final matrix = List.generate(names.length, (_) => List.filled(names.length, 0.0));
    for (final link in links) {
      matrix[index[link.source]!][index[link.target]!] += link.value;
    }
    return D3ChordData(names: names, colors: colors(names.length), matrix: matrix);
  }
}

class D3ChordAssetDiagram extends StatefulWidget {
  final Future<D3ChordData> Function() loadData;
  final D3ChordVariant variant;

  const D3ChordAssetDiagram({super.key, required this.loadData, required this.variant});

  @override
  State<D3ChordAssetDiagram> createState() => _D3ChordAssetDiagramState();
}

class _D3ChordAssetDiagramState extends State<D3ChordAssetDiagram> {
  late Future<D3ChordData> _data = widget.loadData();

  @override
  Widget build(BuildContext context) => FutureBuilder<D3ChordData>(
    future: _data,
    builder: (context, snapshot) {
      if (snapshot.hasData) {
        return D3ChordDiagram(data: snapshot.data!, variant: widget.variant);
      }
      return Center(
        child: snapshot.hasError
            ? TextButton(
                onPressed: () => setState(() => _data = widget.loadData()),
                child: const Text('本地数据加载失败，点击重试'),
              )
            : const CircularProgressIndicator(),
      );
    },
  );
}

class D3ChordDiagram extends StatefulWidget {
  final D3ChordData data;
  final D3ChordVariant variant;

  const D3ChordDiagram({super.key, required this.data, required this.variant});

  @override
  State<D3ChordDiagram> createState() => _D3ChordDiagramState();
}

class _D3ChordDiagramState extends State<D3ChordDiagram> {
  late _ChordGraph _model = _ChordGraph(widget.data, widget.variant);
  late ChartOption _option = _model.buildOption();
  int? _group;
  int? _ribbon;
  Offset? _pointer;

  @override
  void didUpdateWidget(covariant D3ChordDiagram oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data != widget.data || oldWidget.variant != widget.variant) {
      _model.dispose();
      _model = _ChordGraph(widget.data, widget.variant);
      _option = _model.buildOption();
      _group = _ribbon = null;
      _pointer = null;
    }
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  void _inspect(Offset position) {
    final center = Offset(widget.variant.size / 2, widget.variant.size / 2);
    final point = position - center;
    final radius = point.distance;
    final onGroup =
        radius >= widget.variant.innerRadius && radius <= widget.variant.outerRadius + 24;
    // 外圈文字区域投影到弧段，沿用框架命中并保留原例的扩展范围
    final hitPosition = onGroup
        ? center + point / radius * ((widget.variant.innerRadius + widget.variant.outerRadius) / 2)
        : position;
    final runtime = _model.runtime;
    final hit = runtime == null
        ? null
        : const GraphHitTester<int, _ChordFlow>(
            markId: 'chord-graph',
          ).hitTest(runtime.context.viewManager.markViewMap.values, hitPosition);
    final group = hit is GraphNodeHitResult<int, _ChordFlow> ? hit.node.data : null;
    final ribbon = !onGroup && hit is GraphEdgeHitResult<int, _ChordFlow>
        ? _model.edges.indexOf(hit.edge)
        : null;
    setState(() {
      if (_group != group || _ribbon != ribbon) {
        _model.highlight(group, ribbon);
      }
      _group = group;
      _ribbon = ribbon;
      _pointer = group == null && ribbon == null ? null : position;
    });
  }

  String get _tooltip {
    final data = widget.data;
    final variant = widget.variant;
    final format = variant.formatValue;
    if (_group case final int index) {
      if (!variant.directed) {
        return '${data.names[index]}\n${format(_model.groups[index].value)}';
      }
      final outgoing = data.matrix[index].fold(0.0, (a, b) => a + b);
      final incoming = data.matrix.fold(0.0, (sum, row) => sum + row[index]);
      return variant == D3ChordVariant.debt
          ? '${data.names[index]}\n欠款 ${format(outgoing)}\n债权 ${format(incoming)}'
          : '${data.names[index]}\n依赖 → ${format(outgoing)}\n被依赖 ← ${format(incoming)}';
    }
    if (_ribbon case final int index) {
      final ribbon = _model.ribbons[index];
      final s = data.names[ribbon.source];
      final t = data.names[ribbon.target];
      if (variant == D3ChordVariant.debt) {
        return '$s → $t\n欠款 ${format(ribbon.forward)}';
      }
      if (variant == D3ChordVariant.dependencies) {
        return '$s → $t\n${format(ribbon.forward)} 个依赖';
      }
      // 品牌矩阵按当前品牌分行，悬停时将流向还原为旧品牌到新品牌
      final forward = variant == D3ChordVariant.brands ? '$t → $s' : '$s → $t';
      final reverse = variant == D3ChordVariant.brands ? '$s → $t' : '$t → $s';
      return '$forward ${format(ribbon.forward)}'
          '${s == t ? '' : '\n$reverse ${format(ribbon.reverse)}'}';
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final side = widget.variant.size;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: FittedBox(
          fit: BoxFit.contain,
          child: SizedBox.square(
            dimension: side,
            child: MouseRegion(
              onHover: (event) => _inspect(event.localPosition),
              onExit: (_) => setState(() {
                _group = _ribbon = null;
                _pointer = null;
                _model.highlight(null, null);
              }),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) => _inspect(details.localPosition),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ColoredBox(color: Colors.white, child: Chart(_option)),
                    ),
                    if (_pointer case final Offset pointer)
                      Positioned(
                        left: (pointer.dx + 16).clamp(8.0, side - 296),
                        top: (pointer.dy + 16).clamp(8.0, side - 110),
                        child: IgnorePointer(
                          child: Container(
                            constraints: const BoxConstraints(maxWidth: 280),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xEE202124),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _tooltip,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChordArc {
  final int index;
  final double start;
  final double end;
  final double value;

  const _ChordArc(this.index, this.start, this.end, this.value);
}

class _ChordFlow {
  final int source;
  final int target;
  final double forward;
  final double reverse;

  const _ChordFlow(this.source, this.target, this.forward, this.reverse);
}

class _ChordGraph {
  final D3ChordData data;
  final D3ChordVariant variant;
  final List<_ChordFlow> ribbons = [];
  late final Graph<int, _ChordFlow> graph;
  late final List<Edge<_ChordFlow>> edges;
  GraphLayoutRuntime<int, _ChordFlow, ChordVertexAttr<int>, ChordEdgeAttr<int, _ChordFlow>>?
  runtime;
  _ChordAnnotations? _annotations;
  late final selection = GSelectionModel<int, _ChordFlow>(graph);
  late final neighbors = GNeighborsHighlightInteraction<int, _ChordFlow>(
    selection: selection,
    markId: 'chord-graph',
    events: const [],
  );

  _ChordGraph(this.data, this.variant) {
    final matrix = data.matrix;
    final n = matrix.length;
    graph = Graph(directed: variant.directed, allowSelfLoop: true);
    for (var i = 0; i < n; i++) {
      graph.addVertex('$i', value: i);
      for (var j = variant.directed ? 0 : i; j < n; j++) {
        final forward = matrix[i][j];
        final reverse = variant.directed ? forward : matrix[j][i];
        if (forward == 0 && reverse == 0) continue;
        ribbons.add(
          !variant.directed && forward < reverse
              ? _ChordFlow(j, i, reverse, forward)
              : _ChordFlow(i, j, forward, reverse),
        );
      }
    }
    if (variant != D3ChordVariant.hair) {
      ribbons.sort((a, b) => (b.forward + b.reverse).compareTo(a.forward + a.reverse));
    }
    for (var i = 0; i < ribbons.length; i++) {
      final flow = ribbons[i];
      graph.addEdge(
        id: '$i',
        fromVid: '${flow.source}',
        toVid: '${flow.target}',
        value: flow,
        weight: flow.forward,
      );
    }
    edges = graph.edgeIterator.toList();
  }

  List<_ChordArc> get groups => [
    if (runtime case final layout?)
      for (final node in layout.vertexList)
        _ChordArc(
          node.data!,
          layout[node].startAngle + math.pi / 2,
          layout[node].startAngle + layout[node].sweepAngle + math.pi / 2,
          layout[node].value,
        ),
  ];

  _ChordAnnotations get annotations => _annotations ??= _ChordAnnotations(this);

  void highlight(int? group, int? ribbon) {
    if (group != null) {
      neighbors.highlightNode(graph.vertexOf('$group'));
    } else {
      neighbors.clear();
      if (ribbon != null) selection.replace(edges: [edges[ribbon]]);
    }
  }

  void dispose() {
    neighbors.dispose();
    selection.dispose();
  }

  ChartOption buildOption() => ChartOption(
    coord: [CustomCoord()],
    animation: AnimationSpec.none,
    legend: const Legend(show: false),
    toolTip: null,
    interactions: [neighbors],
    advanceConfig: const EngineConfig(enableMarkTiling: false),
    marks: [
      GraphMark<int, _ChordFlow>(
        id: 'chord-graph',
        dataProvider: ConstGraphDataProvider(graph),
        layout: _AnnotatedChordLayout(this),
        animation: AnimationSpec.none,
        tileCache: false,
        stateResolver: (states) =>
            states?.contains(NodeState.inactive) == true ? const _ChordDimFilter() : null,
        encoders: [
          Encoder.of(dim: Dim.animationKey, accessor: (node, _) => node.id),
          Encoder.of(
            dim: Dim.style,
            accessor: (node, _) => _ChordGroupStyle(
              data.colors[node.data!],
              variant == D3ChordVariant.debt ? Colors.white : null,
            ),
          ),
        ],
        edgeStyle: (edge) {
          final flow = edge.data!;
          final colorIndex = variant == D3ChordVariant.brands ? flow.source : flow.target;
          final opacity = variant == D3ChordVariant.hair
              ? 0.7
              : (variant == D3ChordVariant.brands ? 0.8 : 0.75);
          return _ChordRibbonStyle(
            data.colors[colorIndex].withValues(alpha: opacity),
            variant == D3ChordVariant.hair ? Colors.white.withValues(alpha: 0.7) : null,
            variant == D3ChordVariant.hair ? BlendMode.srcOver : BlendMode.multiply,
          );
        },
        label: DataLabel(
          position: (_) => LabelPosition.center,
          text: (element) {
            if (element is! LeafElement) return null;
            final node = element.datum.origin as Vertex<int>;
            final anchor = element.shape.labelPosition(LabelPosition.center).position;
            return LabelData([
              for (final label in annotations.labels)
                if (label.group == node.data)
                  LabelItem(
                    label.text,
                    style: LabelStyle(
                      rotate: Angle.radians(label.rotation),
                      textStyle: _labelStyle(bold: label.bold),
                    ),
                    offset: label.center + Offset(variant.size / 2, variant.size / 2) - anchor,
                  ),
            ]);
          },
        ),
      ),
      ShapeMark<int>(
        id: 'chord-ticks',
        dataProvider: ConstDataProvider([0]),
        xFun: (_, _) => const Num.percent(0.5),
        yFun: (_, _) => const Num.percent(0.5),
        animation: AnimationSpec.none,
        encoders: [Encoder.valueOf(dim: Dim.style, value: const PaintStyle.stroke())],
        shapeBuilder: (_, _, desc) =>
            PathShape(annotations.ticks.shift(desc.boundary.boxCenter), false),
      ),
    ],
  );
}

// 仅补充标签所需的布局结果，弧段分配与弦带路径由框架的 ChordLayout 完成
class _AnnotatedChordLayout extends ChordLayout<int, _ChordFlow> {
  final _ChordGraph model;

  _AnnotatedChordLayout(this.model)
    : super(
        startAngle: -90,
        radius: Num.fixed(model.variant.outerRadius),
        chordWidth: Num.fixed(model.variant.outerRadius - model.variant.innerRadius),
        gap: Num.fixed(model.variant.gap / model.variant.innerRadius),
        directed: model.variant.directed,
        sourceWeight: (edge) => edge.data!.forward,
        targetWeight: (edge) => edge.data!.reverse,
        subgroupSort: (a, b) => b.compareTo(a),
        ribbonPadAngle: model.variant == D3ChordVariant.hair ? 0 : 1 / model.variant.innerRadius,
        ribbonRadiusGap: switch (model.variant) {
          D3ChordVariant.hair => 0,
          D3ChordVariant.debt => 0.5,
          _ => 1,
        },
        selfLoopTension: 0,
        ribbonTension: 1,
      );

  @override
  void onLayout(
    view,
    GraphLayoutRuntime<int, _ChordFlow, ChordVertexAttr<int>, ChordEdgeAttr<int, _ChordFlow>>
    layout,
    ref,
  ) {
    super.onLayout(view, layout, ref);
    model.runtime = layout;
    model._annotations = null;
  }
}

// 原例仅淡化无关弦带，分组弧段保持原有颜色
class _ChordGroupStyle extends PaintStyle {
  const _ChordGroupStyle(Color fill, Color? stroke) : super(fillColor: fill, strokeColor: stroke);

  @override
  Paint asPaint(bool stroke, {Shader? shader, StyleFilter? styleFilter, double? strokeWidth}) =>
      super.asPaint(stroke, shader: shader, strokeWidth: strokeWidth);
}

class _ChordDimFilter implements StyleFilter {
  const _ChordDimFilter();

  @override
  Paint apply(Paint paint) => paint..color = paint.color.withValues(alpha: 0.06);
}

class _ChordRibbonStyle extends PaintStyle {
  final BlendMode blend;

  const _ChordRibbonStyle(Color fill, Color? stroke, this.blend)
    : super(fillColor: fill, strokeColor: stroke);

  @override
  Paint asPaint(bool stroke, {Shader? shader, StyleFilter? styleFilter, double? strokeWidth}) =>
      Paint.from(
        super.asPaint(stroke, shader: shader, styleFilter: styleFilter, strokeWidth: strokeWidth),
      )..blendMode = blend;
}

Offset _point(double radius, double angle) =>
    Offset(radius * math.cos(angle), radius * math.sin(angle));

class _ChordLabel {
  final int group;
  final String text;
  final Offset center;
  final double rotation;
  final bool bold;

  const _ChordLabel(this.group, this.text, this.center, this.rotation, {this.bold = false});
}

class _ChordAnnotations {
  final Path ticks = Path();
  final List<_ChordLabel> labels = [];

  _ChordAnnotations(_ChordGraph geometry) {
    final variant = geometry.variant;
    final data = geometry.data;
    if (variant == D3ChordVariant.brands || variant == D3ChordVariant.hair) {
      final total = geometry.groups.fold(0.0, (sum, group) => sum + group.value);
      final step = TickSteps.tickStep(0, total, 100).toDouble();
      final major = TickSteps.tickStep(0, total, 20).toDouble();
      if (step <= 0 || !step.isFinite) return;
      for (final arc in geometry.groups) {
        for (var tick = 0; tick * step < arc.value; tick++) {
          final value = tick * step;
          final angle = arc.start + value * (arc.end - arc.start) / arc.value;
          final start = _point(variant.outerRadius, angle - math.pi / 2);
          final end = _point(variant.outerRadius + 6, angle - math.pi / 2);
          ticks
            ..moveTo(start.dx, start.dy)
            ..lineTo(end.dx, end.dy);
          final brand = variant == D3ChordVariant.brands && tick == 0;
          final isMajor = (value / major - (value / major).round()).abs() < 1e-6;
          if (variant == D3ChordVariant.brands || isMajor) {
            final left = angle > math.pi;
            final label = brand
                ? (left ? '↑ ${data.names[arc.index]}' : '${data.names[arc.index]} ↓')
                : (variant == D3ChordVariant.brands
                      ? variant.formatValue(value)
                      : '${(value / 1000).round()}k');
            _radialLabel(arc.index, label, variant.outerRadius + 8, angle, bold: brand);
          }
        }
      }
    } else if (variant == D3ChordVariant.dependencies) {
      for (final arc in geometry.groups) {
        _radialLabel(
          arc.index,
          data.names[arc.index],
          variant.outerRadius + 5,
          (arc.start + arc.end) / 2,
        );
      }
    } else {
      for (final arc in geometry.groups) {
        var angle = arc.start;
        // 将圆周文字拆成独立文本标记，保留 D3 的 textPath 排布方向
        for (final character in data.names[arc.index].split('')) {
          final size = _measureLabel(character);
          final half = size.width / (2 * variant.outerRadius);
          labels.add(
            _ChordLabel(
              arc.index,
              character,
              _point(variant.outerRadius + 3 + size.height / 2, angle + half - math.pi / 2),
              angle + half,
            ),
          );
          angle += half * 2;
        }
      }
    }
  }

  void _radialLabel(int group, String text, double radius, double angle, {bool bold = false}) {
    final width = _measureLabel(text, bold: bold).width;
    labels.add(
      _ChordLabel(
        group,
        text,
        _point(radius + width / 2, angle - math.pi / 2),
        angle - math.pi / 2 + (angle > math.pi ? math.pi : 0),
        bold: bold,
      ),
    );
  }
}

TextStyle _labelStyle({bool bold = false}) => TextStyle(
  fontFamily: 'NotoSansSC',
  fontSize: 10,
  color: Colors.black,
  fontWeight: bold ? FontWeight.bold : FontWeight.normal,
);

Size _measureLabel(String text, {bool bold = false}) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: _labelStyle(bold: bold),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final size = painter.size;
  painter.dispose();
  return size;
}
