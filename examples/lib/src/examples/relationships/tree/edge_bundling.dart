import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart' hide Curve;
import 'package:flutter/services.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';
import 'package:graviz_tree/graviz_tree.dart';

import '../../../model/base.dart';

import '../../source_code.g.dart';
import 'controls.dart';

// 合并自 D3 的 Hierarchical edge bundling 与 Hierarchical edge bundling II
// https://observablehq.com/@d3/hierarchical-edge-bundling
// https://observablehq.com/@d3/hierarchical-edge-bundling/2
final edgeBundlingExample = ExampleItem.of(
  '层级边捆绑',
  'assets/previews/relationships/tree/edge_bundling.png',
  sourceCode: exampleSources['relationships/tree/edge_bundling.dart']!,
  builder: (_) => const _EdgeBundlingView(),
);

enum _ColorMode {
  classic('单色高亮', '悬停节点时，红色为它导入的类，蓝色为导入它的类'),
  gradient('渐变', '每条边按导入方向从源（蓝）渐变到目标（红）');

  final String label;
  final String description;

  const _ColorMode(this.label, this.description);
}

class _EdgeBundlingView extends StatefulWidget {
  const _EdgeBundlingView();

  @override
  State<_EdgeBundlingView> createState() => _EdgeBundlingViewState();
}

class _EdgeBundlingViewState extends State<_EdgeBundlingView> {
  static const _dataPath = 'assets/data/hierarchy/tree/flare_imports.json';

  _EdgeBundlingLayout? _layout;
  ChartOption? _option;
  bool _loadFailed = false;
  _ColorMode _mode = _ColorMode.classic;
  _BundleNode? _hovered;

  @override
  void initState() {
    super.initState();
    _loadLayout();
  }

  Future<void> _loadLayout() async {
    try {
      final source = await rootBundle.loadString(_dataPath);
      final layout = _EdgeBundlingLayout.build(
        jsonDecode(source) as List<dynamic>,
      );
      if (!mounted) return;
      setState(() {
        _layout = layout;
        layout.updateHighlight(_mode, _hovered);
        _option = layout.buildOption();
        _loadFailed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadFailed = true);
    }
  }

  void _handleHover(PointerHoverEvent event) {
    final node = _layout?.hitTest(event.localPosition);
    if (node == _hovered) return;
    setState(() {
      _hovered = node;
      _layout!.updateHighlight(_mode, node);
    });
  }

  void _clearHover(PointerExitEvent event) {
    if (_hovered != null) {
      setState(() {
        _hovered = null;
        _layout!.updateHighlight(_mode, null);
      });
    }
  }

  String get _status {
    final node = _hovered;
    if (node == null) return _mode.description;
    return '${node.id} · 导入 ${node.outgoing.length} 个类 · 被 ${node.incoming.length} 个类导入';
  }

  @override
  Widget build(BuildContext context) {
    final layout = _layout;
    if (layout == null) {
      return Center(
        child: _loadFailed
            ? TextButton(
                onPressed: _loadLayout,
                child: const Text('本地数据加载失败，点击重试'),
              )
            : const CircularProgressIndicator(),
      );
    }

    void update(VoidCallback edit) {
      setState(edit);
      _option!.requestLayout(_graphId);
    }

    final settings = layout.settings;
    return TreePanel(
      onReset: () => update(() {
        layout.settings = _BundleSettings();
        _mode = _ColorMode.classic;
        _hovered = null;
        layout.updateHighlight(_mode, null);
      }),
      controls: [
        section('连线'),
        choice('连线样式', settings.bundled, const {
          true: '层级捆绑',
          false: '直线',
        }, (v) => update(() => settings.bundled = v)),
        if (settings.bundled)
          slider(
            '捆绑强度',
            settings.strength,
            (v) => update(() => settings.strength = v),
            max: 1,
            unit: '',
            digits: 2,
          ),
        choice(
          '配色',
          _mode,
          {for (final mode in _ColorMode.values) mode: mode.label},
          (v) => setState(() {
            _mode = v;
            layout.updateHighlight(v, _hovered);
          }),
        ),
        section('布局'),
        choice('布局方向', settings.clockwise, const {
          true: '顺时针',
          false: '逆时针',
        }, (v) => update(() => settings.clockwise = v)),
        slider(
          '旋转角度',
          settings.rotate,
          (v) => update(() => settings.rotate = v),
          min: -180,
          max: 180,
          unit: '°',
        ),
        slider(
          '叶节点半径',
          settings.radius,
          (v) => update(() => settings.radius = v),
          min: 240,
          max: _EdgeBundlingLayout.leafRadius,
        ),
      ],
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Text(
              _status,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Center(
                child: FittedBox(
                  child: SizedBox.square(
                    dimension: _EdgeBundlingLayout.size,
                    child: MouseRegion(
                      onHover: _handleHover,
                      onExit: _clearHover,
                      child: RepaintBoundary(
                        child: ColoredBox(
                          color: Colors.white,
                          child: Chart(_option!),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

const _graphId = 'edge-bundling-graph';

class _BundleSettings {
  bool bundled = true;
  double strength = .85;
  double radius = _EdgeBundlingLayout.leafRadius;
  double rotate = 0;
  bool clockwise = true;
}

const _incomingColor = Color(0xFF0000FF);
const _outgoingColor = Color(0xFFFF0000);
const _bundleEdgeStyles = [
  PaintStyle.stroke(
    strokeColor: Color(0xFFCCCCCC),
    strokeCap: StrokeCap.round,
    strokeJoin: StrokeJoin.round,
  ),
  PaintStyle.stroke(
    strokeColor: _incomingColor,
    strokeCap: StrokeCap.round,
    strokeJoin: StrokeJoin.round,
  ),
  PaintStyle.stroke(
    strokeColor: _outgoingColor,
    strokeCap: StrokeCap.round,
    strokeJoin: StrokeJoin.round,
  ),
];

class _EdgeBundlingLayout {
  static const size = 954.0;
  static const center = Offset(size / 2, size / 2);
  static const leafRadius = size / 2 - 100;

  final Tree<_BundleNode> tree;
  final Graph<_BundleNode, _BundleLink> graph;
  final List<_BundleNode> leaves;
  final List<_BundleLink> links;
  List<_BundleLabel> labels = [];
  late final _layout = _BundleGraphLayout(this);
  var settings = _BundleSettings();
  _ColorMode mode = _ColorMode.classic;
  _BundleNode? hovered;

  void updateHighlight(_ColorMode mode, _BundleNode? hovered) {
    this.mode = mode;
    this.hovered = hovered;
    _layout.updateHighlight();
  }

  _EdgeBundlingLayout(this.tree, this.graph, this.leaves, this.links);

  factory _EdgeBundlingLayout.build(List<dynamic> rows) {
    final tree = Tree<_BundleNode>();
    final byId = <String, _BundleNode>{};
    final root = _BundleNode('flare', 'flare');
    tree.add(null, root);
    byId[root.id] = root;
    for (final row in rows.cast<Map<String, dynamic>>()) {
      var parent = root;
      var id = 'flare';
      for (final name in (row['name'] as String).split('.').skip(1)) {
        id = '$id.$name';
        var node = byId[id];
        if (node == null) {
          node = _BundleNode(name, id);
          byId[id] = node;
          tree.add(parent, node);
        }
        parent = node;
      }
      parent.imports = (row['imports'] as List).cast<String>();
    }
    tree.sort((a, b) {
      final height = a.height.compareTo(b.height);
      return height != 0 ? height : a.data.name.compareTo(b.data.name);
    });
    final nodes = <TreeNode<_BundleNode>>[];
    tree.visitBefore((node) {
      nodes.add(node);
      return VisitResult.continueVisit;
    });
    final leaves = [
      for (final node in nodes)
        if (node.isLeaf) node.data,
    ];
    final graph = Graph<_BundleNode, _BundleLink>(directed: true);
    for (final node in nodes) {
      graph.addVertex(node.data.id, value: node.data);
    }
    final links = <_BundleLink>[];
    for (final source in leaves) {
      for (final id in source.imports) {
        final target = byId[id];
        if (target == null) continue;
        final link = _BundleLink(source, target);
        source.outgoing.add(link);
        target.incoming.add(link);
        links.add(link);
        graph.addEdge(
          id: '${source.id}→$id',
          fromVid: source.id,
          toVid: id,
          value: link,
        );
      }
    }
    return _EdgeBundlingLayout(tree, graph, leaves, links);
  }

  ChartOption buildOption() => ChartOption(
    coord: [CustomCoord()],
    animation: AnimationSpec.none,
    legend: Legend.none,
    toolTip: null,
    interactions: Interactions.none,
    advanceConfig: const EngineConfig(enableMarkTiling: false),
    marks: [
      GraphMark<_BundleNode, _BundleLink>(
        id: _graphId,
        dataProvider: ConstGraphDataProvider(graph),
        layout: _layout,
        lineStyle: _D3BundleCurve(this),
        animation: AnimationSpec.none,
        tileCache: false,
        // 白底上叠加 20% 黑色等效于用 #CCC 正片叠底，避免逐条连线读取背景
        stateResolver: (_) =>
            hovered == null ? const TintFilter(Color(0x33000000)) : null,
        encoders: [keyOf((node) => node.id), colorValue(Colors.black)],
        edgeStyle: (edge) =>
            _bundleEdgeStyles[mode != _ColorMode.classic
                ? 0
                : edge.data!.source == hovered
                ? 2
                : edge.data!.target == hovered
                ? 1
                : 0],
      ),
    ],
  );

  _BundleNode? hitTest(Offset position) {
    final local = position - center;
    for (final label in labels) {
      if (label.contains(local)) return label.node;
    }
    return null;
  }
}

// 将框架聚类布局的结果转成极坐标，再为导入关系生成沿祖先路径捆绑的边
class _BundleGraphLayout
    extends
        StaticGraphLayout<
          _BundleNode,
          _BundleLink,
          _BundleVertexAttr,
          _BundleEdgeAttr
        > {
  final _EdgeBundlingLayout model;
  CoreMarkView? _view;
  GraphLayoutRuntime<
    _BundleNode,
    _BundleLink,
    _BundleVertexAttr,
    _BundleEdgeAttr
  >?
  _runtime;

  _BundleGraphLayout(this.model);

  void updateHighlight() {
    final view = _view;
    final runtime = _runtime;
    if (view == null || runtime == null || view.isDisposed) return;
    _updateHighlight(view, runtime, updateStore: true);
    view.repaint();
  }

  @override
  _BundleVertexAttr buildVertexAttr(ele, Vertex<_BundleNode> vertex) =>
      _BundleVertexAttr();

  @override
  _BundleEdgeAttr buildEdgeAttr(Edge<_BundleLink> edge) =>
      _BundleEdgeAttr(model);

  @override
  void onLayout(
    CoreMarkView view,
    GraphLayoutRuntime<
      _BundleNode,
      _BundleLink,
      _BundleVertexAttr,
      _BundleEdgeAttr
    >
    runtime,
    LayoutCallback ref,
  ) {
    final treeNodes = [model.tree.root!, ...model.tree.root!.descendants];
    final treeRuntime =
        TreeLayoutRuntime<_BundleNode, Rect2LayoutAttr, LineLayoutAttr>(
          context: view.context,
          mark: view.mark,
          data: model.tree,
          vertexNodeMap: {
            for (final node in treeNodes)
              node: runtime.element(model.graph.vertexOf(node.data.id))!,
          },
          vertexBuilder: (node) => runtime[model.graph.vertexOf(node.data.id)],
          edgeBuilder: (_, _) => LineLayoutAttr(),
          nodeIdGetter: (node) => node.data.id,
        );
    ClusterLayout<_BundleNode>().layoutNodes(view, treeRuntime, model.tree, 0);
    final settings = model.settings;
    final angleStep = (settings.clockwise ? 1 : -1) * math.pi * 2 / view.width;
    final start = settings.rotate * math.pi / 180;
    for (final node in treeNodes) {
      final attr = treeRuntime[node];
      node.data
        ..angle = (start + attr.x * angleStep) % (math.pi * 2)
        ..radius = attr.y / view.height * settings.radius;
    }
    model.labels = [for (final node in model.leaves) _BundleLabel(node)];
    final labelByNode = {for (final label in model.labels) label.node: label};
    for (final vertex in runtime.vertexList) {
      runtime[vertex].label = labelByNode[vertex.data];
    }
    for (final edge in runtime.edgeList) {
      final link = edge.data!;
      final points = [
        for (final node in model.tree.findPath(link.source, link.target))
          node.data.position,
      ];
      runtime.edgeAttr(edge).curves = view.mark.lineStyle.apply(points);
    }
    _view = view;
    _runtime = runtime;
    _updateHighlight(view, runtime);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_prepareGradients(view, runtime));
    });
  }

  Future<void> _prepareGradients(
    CoreMarkView view,
    GraphLayoutRuntime<
      _BundleNode,
      _BundleLink,
      _BundleVertexAttr,
      _BundleEdgeAttr
    >
    runtime,
  ) async {
    await Future<void>.delayed(Duration.zero);
    final watch = Stopwatch()..start();
    for (final edge in runtime.edgeList) {
      if (view.isDisposed || !identical(view.renderData, runtime)) return;
      final shape = runtime.edgeMap[edge]?.shape;
      if (shape is _BundleEdgeShape && shape.curves.isNotEmpty) {
        shape.prepareGradient();
      }
      // 首帧后分批准备渐变，每批让出事件循环以响应鼠标与页面绘制
      if (watch.elapsedMicroseconds >= 3000) {
        await Future<void>.delayed(Duration.zero);
        watch.reset();
      }
    }
  }

  void _updateHighlight(
    CoreMarkView view,
    GraphLayoutRuntime<
      _BundleNode,
      _BundleLink,
      _BundleVertexAttr,
      _BundleEdgeAttr
    >
    runtime, {
    bool updateStore = false,
  }) {
    final mode = model.mode;
    final hovered = model.hovered;
    final incoming = {
      for (final link in hovered?.incoming ?? <_BundleLink>[]) link.source,
    };
    final outgoing = {
      for (final link in hovered?.outgoing ?? <_BundleLink>[]) link.target,
    };
    for (final vertex in runtime.vertexList) {
      final node = vertex.data!;
      final attr = runtime[vertex];
      final bold =
          node == hovered ||
          (mode == _ColorMode.classic &&
              (incoming.contains(node) || outgoing.contains(node)));
      final color = mode == _ColorMode.classic && incoming.contains(node)
          ? _incomingColor
          : mode == _ColorMode.classic && outgoing.contains(node)
          ? _outgoingColor
          : Colors.black;
      if (attr.bold == bold && attr.color == color) continue;
      attr
        ..bold = bold
        ..color = color;
      final element = runtime.element(vertex)!;
      view.updateNodeShape(element);
      // 只更新字重或颜色变化的标签索引，保留其余节点与连线
      if (updateStore) view.elementStore.update(element);
    }
    final groups = List.generate(3, (_) => <Edge<_BundleLink>>[]);
    for (final edge in runtime.edgeList) {
      final link = edge.data!;
      final rank = mode != _ColorMode.classic
          ? 0
          : link.source == hovered
          ? 2
          : link.target == hovered
          ? 1
          : 0;
      groups[rank].add(edge);
      final element = runtime.edgeMap[edge]!;
      final style = _bundleEdgeStyles[rank];
      if (!identical(element.style, style)) element.style = style;
      element.applyStateResolver();
    }
    final ordered = {
      for (final group in groups)
        for (final edge in group) edge: runtime.edgeMap[edge]!,
    };
    var order = 0;
    for (final element in ordered.values) {
      element.drawOrder = order++;
    }
    runtime.edgeMap
      ..clear()
      ..addAll(ordered);
  }
}

class _BundleVertexAttr extends Rect2LayoutAttr {
  _BundleLabel? label;
  bool bold = false;
  Color color = Colors.black;

  _BundleVertexAttr() : super(width: 0, height: 0);

  @override
  Shape toShape(view, element, type, lineStyle, dash) {
    final label = this.label;
    if (label == null) return EmptyShape();
    return TextShape(
      text: label.node.name,
      alignPoint: _EdgeBundlingLayout.center + label.centerFor(bold),
      align: Alignment.center,
      labelStyle: LabelStyle(
        rotate: Angle.radians(label.rotation),
        textStyle: _bundleTextStyle(bold, color),
      ),
    );
  }
}

class _BundleEdgeAttr extends LayoutAttr {
  final _EdgeBundlingLayout model;
  List<Curve> curves = [];

  _BundleEdgeAttr(this.model);

  @override
  Shape toShape(view, element, type, lineStyle, dash) =>
      _BundleEdgeShape(model, curves);
}

// 两种配色复用同一图形，渐变沿曲线采样并交给 GPU 插值
class _BundleEdgeShape extends Shape with ShapeMixin {
  static const _steps = 64;
  static final _colors = [
    for (var i = 0; i <= _steps; i++)
      _interpolateRdBu(1 - _easeQuadInOut(i / _steps)).toARGB32(),
  ];
  static final _meshColors = Int32List.fromList([
    for (final color in _colors) ...[
      color & 0x00FFFFFF,
      color,
      color & 0x00FFFFFF,
    ],
  ]);
  static final _meshIndices = Uint16List.fromList([
    for (var i = 0; i < _steps; i++) ...[
      i * 3,
      i * 3 + 3,
      i * 3 + 1,
      i * 3 + 1,
      i * 3 + 3,
      i * 3 + 4,
      i * 3 + 1,
      i * 3 + 4,
      i * 3 + 2,
      i * 3 + 2,
      i * 3 + 4,
      i * 3 + 5,
    ],
  ]);
  // 渐变由顶点颜色插值，叠加到画布时使用默认的 srcOver
  static final _paint = Paint();
  final _EdgeBundlingLayout model;
  final List<Curve> curves;
  final Path path;
  ui.Vertices? _mesh;

  _BundleEdgeShape(this.model, this.curves)
    : path = _curvePath(curves).shift(_EdgeBundlingLayout.center);

  ui.Vertices _buildMesh() {
    final positions = Float32List((_steps + 1) * 6);
    for (var i = 0; i <= _steps; i++) {
      final position = i / _steps * curves.length;
      final index = math.min(position.floor(), curves.length - 1);
      final curve = curves[index];
      final t = position - index;
      final u = 1 - t;
      final x =
          u * u * u * curve.start.dx +
          3 * u * u * t * curve.c1.dx +
          3 * u * t * t * curve.c2.dx +
          t * t * t * curve.end.dx +
          _EdgeBundlingLayout.center.dx;
      final y =
          u * u * u * curve.start.dy +
          3 * u * u * t * curve.c1.dy +
          3 * u * t * t * curve.c2.dy +
          t * t * t * curve.end.dy +
          _EdgeBundlingLayout.center.dy;
      final dx =
          3 * u * u * (curve.c1.dx - curve.start.dx) +
          6 * u * t * (curve.c2.dx - curve.c1.dx) +
          3 * t * t * (curve.end.dx - curve.c2.dx);
      final dy =
          3 * u * u * (curve.c1.dy - curve.start.dy) +
          6 * u * t * (curve.c2.dy - curve.c1.dy) +
          3 * t * t * (curve.end.dy - curve.c2.dy);
      final length = math.sqrt(dx * dx + dy * dy);
      final nx = length > 1e-9 ? -dy / length : 0.0;
      final ny = length > 1e-9 ? dx / length : 1.0;
      final offset = i * 6;
      positions[offset] = x - nx;
      positions[offset + 1] = y - ny;
      positions[offset + 2] = x;
      positions[offset + 3] = y;
      positions[offset + 4] = x + nx;
      positions[offset + 5] = y + ny;
    }
    // 共用颜色与索引数据，仅为每条边生成坐标，透明外缘平滑细线边界
    return ui.Vertices.raw(
      ui.VertexMode.triangles,
      positions,
      colors: _meshColors,
      indices: _meshIndices,
    );
  }

  ui.Vertices prepareGradient() => _mesh ??= _buildMesh();

  @override
  Boundary onBoundary() => RectBoundary.fromRect(path.getBounds().inflate(1));
  @override
  Path getPath() => path;
  @override
  bool contains(Offset point, {double accuracy = 1e-9}) => false;
  @override
  List<Curve> onBuildSegments() => const [];
  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, double t) {
    if (model.mode == _ColorMode.classic || curves.isEmpty) {
      canvas.drawPath(path, getStrokePaint(style));
    } else {
      canvas.drawVertices(prepareGradient(), BlendMode.dst, _paint);
    }
  }

  @override
  void dispose() {
    _mesh?.dispose();
    super.dispose();
  }
}

Path _curvePath(List<Curve> curves) {
  if (curves.isEmpty) return Path();
  final path = Path()..moveTo(curves.first.start.dx, curves.first.start.dy);
  for (final curve in curves) {
    path.cubicTo(
      curve.c1.dx,
      curve.c1.dy,
      curve.c2.dx,
      curve.c2.dy,
      curve.end.dx,
      curve.end.dy,
    );
  }
  return path;
}

// 框架 LineStyle 的 D3 curveBundle 适配，补足其 Basis 端点处理
class _D3BundleCurve implements LineStyle {
  final _EdgeBundlingLayout model;
  const _D3BundleCurve(this.model);

  @override
  List<Curve> apply(List<Offset> input) {
    if (input.length < 2) return [];
    final strength = model.settings.strength;
    if (!model.settings.bundled || strength == 0) {
      return [CurveUtil.ofLine(input.first, input.last)];
    }
    final first = input.first;
    final delta = input.last - first;
    final points = [
      for (var i = 0; i < input.length; i++)
        Offset.lerp(
          first + delta * (i / (input.length - 1)),
          input[i],
          strength,
        )!,
    ];
    Curve line(Offset a, Offset b) =>
        Curve.of(a, Offset.lerp(a, b, 1 / 3)!, Offset.lerp(a, b, 2 / 3)!, b);
    if (points.length == 2) return [line(points.first, points.last)];
    var x0 = points[0];
    var x1 = points[1];
    var current = (x0 * 5 + x1) / 6;
    final curves = [line(points.first, current)];
    for (var i = 2; i < points.length; i++) {
      final x = points[i];
      final end = (x0 + x1 * 4 + x) / 6;
      curves.add(Curve.of(current, (x0 * 2 + x1) / 3, (x0 + x1 * 2) / 3, end));
      current = end;
      x0 = x1;
      x1 = x;
    }
    final end = (x0 + x1 * 5) / 6;
    curves.add(Curve.of(current, (x0 * 2 + x1) / 3, (x0 + x1 * 2) / 3, end));
    curves.add(line(end, points.last));
    return curves;
  }
}

class _BundleNode {
  final String name;
  final String id;
  List<String> imports = const [];
  final List<_BundleLink> incoming = [];
  final List<_BundleLink> outgoing = [];
  double angle = 0;
  double radius = 0;
  _BundleNode(this.name, this.id);
  Offset get position =>
      Offset(math.sin(angle) * radius, -math.cos(angle) * radius);
}

class _BundleLink {
  final _BundleNode source;
  final _BundleNode target;
  _BundleLink(this.source, this.target);
}

class _BundleLabel {
  final _BundleNode node;
  final Size normalSize;
  final bool right;
  final double rotation;
  late final Size boldSize = _measureBundleLabel(node.name, true);

  _BundleLabel(this.node)
    : normalSize = _measureBundleLabel(node.name, false),
      right = node.angle < math.pi,
      rotation =
          node.angle - math.pi / 2 + (node.angle < math.pi ? 0 : math.pi);

  Offset centerFor(bool bold) {
    final width = (bold ? boldSize : normalSize).width;
    final x = (right ? 1 : -1) * (6 + width / 2);
    return node.position +
        Offset(math.cos(rotation) * x, math.sin(rotation) * x);
  }

  bool contains(Offset point) {
    final delta = point - node.position;
    final cos = math.cos(rotation);
    final sin = math.sin(rotation);
    final local = Offset(
      delta.dx * cos + delta.dy * sin,
      -delta.dx * sin + delta.dy * cos,
    );
    final rect = Rect.fromLTWH(
      right ? 6 : -6 - normalSize.width,
      -normalSize.height / 2,
      normalSize.width,
      normalSize.height,
    );
    return rect.inflate(3).contains(local);
  }
}

TextStyle _bundleTextStyle(bool bold, Color color) => TextStyle(
  fontFamily: 'NotoSansSC',
  fontSize: 10,
  fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
  color: color,
);

Size _measureBundleLabel(String text, bool bold) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: _bundleTextStyle(bold, Colors.black)),
    textDirection: TextDirection.ltr,
  )..layout();
  final size = painter.size;
  painter.dispose();
  return size;
}

const _rdBuStops = [
  Color(0xFF67001F),
  Color(0xFFB2182B),
  Color(0xFFD6604D),
  Color(0xFFF4A582),
  Color(0xFFFDDBC7),
  Color(0xFFF7F7F7),
  Color(0xFFD1E5F0),
  Color(0xFF92C5DE),
  Color(0xFF4393C3),
  Color(0xFF2166AC),
  Color(0xFF053061),
];

// 对应 d3.interpolateRdBu：RdBu 调色板的 RGB 基样条插值
Color _interpolateRdBu(double t) {
  int channel(double value) => (value * 255).round().clamp(0, 255).toInt();
  final reds = [for (final color in _rdBuStops) color.r];
  final greens = [for (final color in _rdBuStops) color.g];
  final blues = [for (final color in _rdBuStops) color.b];
  return Color.fromARGB(
    255,
    channel(_basisValue(t, reds)),
    channel(_basisValue(t, greens)),
    channel(_basisValue(t, blues)),
  );
}

double _basisValue(double t, List<double> values) {
  final n = values.length - 1;
  var position = t;
  int index;
  if (t <= 0) {
    position = 0;
    index = 0;
  } else if (t >= 1) {
    position = 1;
    index = n - 1;
  } else {
    index = (t * n).floor();
  }
  final v1 = values[index];
  final v2 = values[index + 1];
  final v0 = index > 0 ? values[index - 1] : 2 * v1 - v2;
  final v3 = index < n - 1 ? values[index + 2] : 2 * v2 - v1;
  return _basisSpline((position - index / n) * n, v0, v1, v2, v3);
}

double _basisSpline(double t, double v0, double v1, double v2, double v3) {
  final t2 = t * t;
  final t3 = t2 * t;
  return ((1 - 3 * t + 3 * t2 - t3) * v0 +
          (4 - 6 * t2 + 3 * t3) * v1 +
          (1 + 3 * t + 3 * t2 - 3 * t3) * v2 +
          t3 * v3) /
      6;
}

double _easeQuadInOut(double t) {
  final x = t * 2;
  return (x <= 1 ? x * x : (x - 1) * (2 - (x - 1)) + 1) / 2;
}
