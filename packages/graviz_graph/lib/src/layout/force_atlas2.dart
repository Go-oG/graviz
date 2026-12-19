import 'dart:math';
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';
import 'package:vector_math/vector_math.dart';

extension Vector2Ext on Vector2 {
  double get magnitude => sqrt(x * x + y * y);
}

class FALayoutAttr extends LayoutAttr {
  final String id;
  Size size;

  /// 模拟坐标。启用视图适配时，通过 [ForceAtlas2Layout.nodeDragPosition] 获取显示坐标。
  Vector2 position;
  Vector2 force;
  Vector2 oldForce;

  /// 可见子图中的度加一，无向边在每个端点只计一次。
  double mass;

  int _index = 0;
  double _radius = 0;
  double _swinging = 0;
  bool _pinned = false;
  _FATransform _transform = _FATransform();

  Offset get _displayPosition => offsetPosition(
    Offset(
      position.x * _transform.scale + _transform.origin.dx,
      position.y * _transform.scale + _transform.origin.dy,
    ),
  );

  void _setDisplayPosition(Offset point) {
    final local =
        (point - (layoutOffset ?? Offset.zero) - _transform.origin) /
        _transform.scale;
    position.setValues(local.dx, local.dy);
  }

  void _syncPin(Offset? pin) {
    _pinned = pin != null;
    if (pin != null) _setDisplayPosition(pin);
  }

  FALayoutAttr({
    required this.size,
    required this.id,
    double x = double.nan,
    double y = double.nan,
    this.mass = 1.0,
  }) : position = Vector2(x, y),
       force = Vector2(0, 0),
       oldForce = Vector2(0, 0);

  @override
  RectBoundary createBoundary(MarkView view) => RectBoundary.fromCenter(
    center: _displayPosition,
    width: size.width * _transform.scale,
    height: size.height * _transform.scale,
  );

  @override
  bool updateShapePosition(MarkView view, MarkElement element) {
    final shape = element.shape;
    if (shape.runtimeType != CircleShape ||
        element.generateShapeType().runtimeType != CircleShapeSpec) {
      return false;
    }
    (shape as CircleShape).updateGeometry(
      _displayPosition,
      size.shortestSide * _transform.scale / 2,
    );
    return true;
  }

  @override
  Future<Shape> toShape(
    view,
    element,
    shapeType,
    lineStyle,
    List<double> dash,
  ) async {
    final boundary = createBoundary(view);
    var s = await chartFactory.createShape(
      view,
      shapeType,
      ShapeDesc(
        element: element,
        boundary: boundary,
        dash: dash,
        lineStyle: lineStyle,
      ),
    );
    s ??= CircleShape(
      center: boundary.boxCenter,
      radius: boundary.size.shortestSide / 2,
      dash: dash,
    );
    return s;
  }
}

typedef _FALink = (FALayoutAttr, FALayoutAttr);

// 同一轮布局的节点共享显示变换，不把缩放后的距离带回下一轮受力计算。
class _FATransform {
  double scale = 1;
  Offset origin = Offset.zero;

  void setScale(Offset center, double value) {
    if (scale == value) return;
    scale = value;
    origin = center * (1 - scale);
  }
}

class _FACache<V, E> {
  final GraphLayoutRuntime<V, E, FALayoutAttr, LineLayoutAttr> runtime;
  final List<FALayoutAttr> attrs;
  final List<_FALink> links;
  final Offset center;
  final double maxStep;
  final bool useTree;
  final bool avoidOverlap;
  final int iterations;

  final transform = _FATransform();
  double globalSpeed = 0;
  int restoreAt = 0;
  late List<FALayoutAttr> active = attrs;
  late List<_FALink> activeLinks = links;

  _FACache(
    this.runtime,
    this.attrs,
    this.links,
    this.center, {
    required this.maxStep,
    required this.useTree,
    required this.avoidOverlap,
    required this.iterations,
  });
}

/// ForceAtlas2，力与自适应步长参照 AntV Layout v5 的 force-atlas2/simulation.ts。
class ForceAtlas2Layout<V, E>
    extends DynamicGraphLayout<Size, V, E, FALayoutAttr, LineLayoutAttr> {
  /// 指向画布中心的重力系数 (kg)。
  final double gravity;

  /// 斥力系数 (kr)，越大布局越松散。
  final double scalingRatio;

  /// 根据牵引与摆动调整全局速度的系数 (tao)。
  final double jitterTolerance;

  /// 使用对数吸引力，适合展示社区结构。
  final bool useLinLogMode;

  /// 按各端点的度数减弱吸引力。
  final bool dissuadeHubs;

  /// 计算节点边界间的距离。默认在使用精确斥力时开启，显式开启会停用 Barnes-Hut。
  final bool? preventOverlap;

  /// 默认超过 250 个节点时启用 Barnes-Hut 近似。
  final bool? barnesHut;

  /// 默认超过 100 个节点时先布局骨干，再放回叶节点。
  /// 存在固定节点或限时运行时直接布局全图，避免在恢复叶节点前被中断。
  final bool? prune;

  /// 以画布中心为原点等比缩小超出视图的图形。固定节点时保持当前比例。
  /// 关闭后模拟单位与逻辑像素一一对应。
  final bool fitView;

  /// 局部速度系数 (ks)。
  final double speed;

  /// 单次迭代的最大位移 (ksmax)，单位为逻辑像素。
  final double maxDisplacement;

  /// 额外限制单次位移不超过画布短边的指定比例。
  final double maxDisplacementRatio;

  /// 所有节点的位移均不超过此值时停止迭代。
  final double minMovement;

  /// Barnes-Hut 近似阈值，越小越精确。
  final double theta;

  static const _epsilon = 1e-4;
  static const _goldenAngle = pi * (3 - 2.23606797749979);
  final bool _autoIterations;
  _FACache<V, E>? _cache;

  late FALayoutAttr _bhNode;
  late final double _theta2 = theta * theta;

  /// 默认沿用 Graviz 的斥力系数 20。使用 AntV v5 的点模型时可设置
  /// `scalingRatio: 5, preventOverlap: false, theta: 0.5, fitView: false`。
  /// 不指定 [maxIterations] 时根据节点数量最多执行 250、1000 或 1200 步。
  ForceAtlas2Layout({
    this.scalingRatio = 20,
    this.gravity = 1,
    this.jitterTolerance = 0.1,
    this.speed = 0.1,
    this.useLinLogMode = false,
    this.dissuadeHubs = false,
    this.preventOverlap,
    this.barnesHut,
    this.prune,
    this.fitView = true,
    this.maxDisplacement = 10,
    this.maxDisplacementRatio = 0.05,
    this.minMovement = 0,
    this.theta = 0.8,
    Fun2<Vertex<V>, Size>? sizeFun,
    super.fpsRatio,
    super.maxFrameBudget,
    int? maxIterations,
    super.maxLayoutDuration,
    super.nodeSpaceFun,
    Fun2<Vertex<V>, Size>? nodeSizeFun,
  }) : _autoIterations = maxIterations == null,
       super(
         maxIterations: maxIterations ?? 1200,
         nodeSizeFun: nodeSizeFun ?? sizeFun,
       );

  @override
  LineLayoutAttr buildEdgeAttr(Edge<E> edge) => EdgeLineAttr<V, E>();

  @override
  FALayoutAttr buildVertexAttr(ele, Vertex<V> vertex) =>
      FALayoutAttr(id: vertex.id, size: getNodeSize(ele, vertex));

  @override
  Offset? nodeDragPosition(
    GraphLayoutRuntime<V, E, FALayoutAttr, LineLayoutAttr> runtime,
    Vertex<V> node,
  ) {
    final point = runtime[node]._displayPosition;
    return point.isFinite ? point : null;
  }

  @override
  void dragNode(
    GraphView<V, E> view,
    GraphLayoutRuntime<V, E, FALayoutAttr, LineLayoutAttr> runtime,
    Vertex<V> node,
    Offset position,
  ) {
    final attr = runtime[node];
    attr._setDisplayPosition(position);
    attr.force.setZero();
    attr.oldForce.setZero();
    if (runtime.pinnedPositions.containsKey(node.id)) {
      runtime.pinnedPositions[node.id] = position;
    }
  }

  @override
  void applyNodePin(
    GraphView<V, E> view,
    GraphLayoutRuntime<V, E, FALayoutAttr, LineLayoutAttr> runtime,
    Vertex<V> node,
  ) {
    // 刷新图形时保留上一轮的力，避免帧率改变全局速度。
    runtime[node]._syncPin(runtime.pinnedPositions[node.id]);
  }

  @override
  void stopLayout() {
    _cache = null;
    super.stopLayout();
  }

  @override
  Size onBuildTickData(
    CoreMarkView view,
    GraphLayoutRuntime<V, E, FALayoutAttr, LineLayoutAttr> layout,
  ) {
    final size = view.size;
    final validSize = size.isFinite && !size.isEmpty;
    final center = validSize ? size.center(Offset.zero) : Offset.zero;
    final maxStep = validSize
        ? min(maxDisplacement, size.shortestSide * maxDisplacementRatio)
        : maxDisplacement;
    final nodes = layout.vertexNodeMap.keys;
    final n = nodes.length;
    final useTree = (barnesHut ?? n > 250) && preventOverlap != true;
    final avoidOverlap = preventOverlap ?? !useTree;
    final iterations = _autoIterations
        ? switch (n) {
            <= 100 => 250,
            <= 200 => 1000,
            _ => 1200,
          }
        : maxIterations;
    final attrs = <FALayoutAttr>[];
    final byId = <String, FALayoutAttr>{};
    final step = validSize ? size.shortestSide * 0.45 / sqrt(max(1, n)) : 20.0;
    for (final node in nodes) {
      final attr = layout[node];
      final i = attrs.length;
      attr._index = i;
      attr.mass = 1;
      attr._radius = avoidOverlap
          ? attr.size.longestSide / 2 + getNodeSpace(node)
          : 0;
      attr.force.setZero();
      attr.oldForce.setZero();
      if (n == 1) {
        attr.position.setValues(center.dx, center.dy);
      } else if (!attr.position.x.isFinite || !attr.position.y.isFinite) {
        final r = step * sqrt(i + 0.5);
        final angle = i * _goldenAngle;
        attr.position.setValues(
          center.dx + r * cos(angle),
          center.dy + r * sin(angle),
        );
      }
      attrs.add(attr);
      byId[node.id] = attr;
    }

    // 按渲染后的子图计算度数。dart_graph 的无向边同时出现在入度和出度中。
    final links = <_FALink>[];
    for (final edge in layout.unmodifiedEdges) {
      final a = byId[edge.from];
      final b = byId[edge.to];
      if (a == null || b == null) continue;
      a.mass++;
      b.mass++;
      if (a != b) links.add((a, b));
    }
    final cache = _FACache(
      layout,
      attrs,
      links,
      center,
      maxStep: maxStep,
      useTree: useTree,
      avoidOverlap: avoidOverlap,
      iterations: iterations,
    );
    _cache = cache;
    if (fitView && n > 1 && layout.pinnedPositions.isNotEmpty) {
      for (final id in layout.pinnedPositions.keys) {
        final pinned = byId[id];
        if (pinned == null) continue;
        cache.transform.setScale(center, pinned._transform.scale);
        break;
      }
    }
    for (final a in attrs) {
      a._transform = cache.transform;
      a._syncPin(layout.pinnedPositions[a.id]);
    }
    if ((prune ?? n > 100) &&
        iterations > 1 &&
        layout.pinnedPositions.isEmpty &&
        maxLayoutDuration == null) {
      final core = attrs.where((a) => a.mass > 2).toList();
      if (core.isNotEmpty && core.length < n) {
        cache.active = core;
        cache.activeLinks = links
            .where((link) => link.$1.mass > 2 && link.$2.mass > 2)
            .toList();
        // 恢复叶节点的迭代也计入调用方指定的总预算。
        cache.restoreAt = iterations - min(100, iterations ~/ 2);
      }
    }
    return size;
  }

  void _restoreLeaves(_FACache<V, E> cache) {
    for (final (a, b) in cache.links) {
      if ((a.mass > 2) == (b.mass > 2)) continue;
      final (leaf, parent) = a.mass <= 2 ? (a, b) : (b, a);
      if (leaf._pinned) continue;
      final angle = leaf._index * _goldenAngle;
      final r = 1 + leaf._radius + parent._radius;
      leaf.position.setValues(
        parent.position.x + r * cos(angle),
        parent.position.y + r * sin(angle),
      );
    }
    cache.active = cache.attrs;
    cache.activeLinks = cache.links;
    cache.restoreAt = 0;
    cache.globalSpeed = 0;
    for (final attr in cache.attrs) {
      attr.force.setZero();
    }
  }

  @override
  HandleResult onTickLayout(
    CoreMarkView view,
    GraphLayoutRuntime<V, E, FALayoutAttr, LineLayoutAttr> layout,
    int tickIndex,
    double deltaTime,
    Size tickData,
  ) {
    if (!identical(view.renderData, layout)) return HandleResult.stopped;
    final cache = _cache;
    if (cache == null ||
        !identical(cache.runtime, layout) ||
        cache.attrs.length < 2) {
      return HandleResult.stopped;
    }

    if (cache.restoreAt > 0 &&
        (tickIndex >= cache.restoreAt || layout.pinnedPositions.isNotEmpty)) {
      _restoreLeaves(cache);
    }
    final attrs = cache.active;
    for (final a in attrs) {
      a._syncPin(layout.pinnedPositions[a.id]);
      final prev = a.oldForce;
      a.oldForce = a.force;
      a.force = prev..setZero();
    }

    _attract(cache.activeLinks, cache.avoidOverlap);
    if (cache.useTree) {
      final tree = QuadTree.fromList<FALayoutAttr>(_getX, _getY, attrs);
      tree.visitAfter(_prepareBH);
      for (final a in attrs) {
        _bhNode = a;
        tree.visit(_visitBH);
      }
    } else {
      for (var i = 0; i < attrs.length; i++) {
        for (var j = i + 1; j < attrs.length; j++) {
          _repel(attrs[i], attrs[j], cache.avoidOverlap);
        }
      }
    }
    if (gravity > 0) {
      for (final a in attrs) {
        final dx = a.position.x - cache.center.dx;
        final dy = a.position.y - cache.center.dy;
        final factor =
            gravity * a.mass / max(_epsilon, sqrt(dx * dx + dy * dy));
        a.force.x -= dx * factor;
        a.force.y -= dy * factor;
      }
    }

    final movement = _move(cache);
    if (fitView &&
        layout.pinnedPositions.isEmpty &&
        cache.center != Offset.zero) {
      _fitView(cache);
    }
    if (tickIndex + 1 >= cache.iterations) return HandleResult.stopped;
    if (movement <= minMovement) {
      if (cache.restoreAt == 0) return HandleResult.stopped;
      _restoreLeaves(cache);
    }
    return HandleResult.continuance;
  }

  // 只变换显示坐标，不把缩放后的距离带回下一轮受力计算。
  void _fitView(_FACache<V, E> cache) {
    final center = cache.center;
    var rx = center.dx;
    var ry = center.dy;
    for (final a in cache.attrs) {
      rx = max(rx, (a.position.x - center.dx).abs() + a.size.width / 2);
      ry = max(ry, (a.position.y - center.dy).abs() + a.size.height / 2);
    }
    cache.transform.setScale(center, min(center.dx / rx, center.dy / ry));
  }

  void _attract(List<_FALink> links, bool avoidOverlap) {
    // v5 每条边提供一次吸引力，与数据中的权重无关（未指定时 Edge.weight 为 0）。
    for (final (a, b) in links) {
      final dx = b.position.x - a.position.x;
      final dy = b.position.y - a.position.y;
      var factor = 1.0;
      if (avoidOverlap || useLinLogMode) {
        final distance = max(_epsilon, sqrt(dx * dx + dy * dy));
        final gap = max(0.0, distance - a._radius - b._radius);
        factor =
            (useLinLogMode && !dissuadeHubs ? log(1 + gap) : gap) / distance;
      }
      final fa = dissuadeHubs ? factor / (a.mass - 1) : factor;
      final fb = dissuadeHubs ? factor / (b.mass - 1) : factor;
      a.force.x += dx * fa;
      a.force.y += dy * fa;
      b.force.x -= dx * fb;
      b.force.y -= dy * fb;
    }
  }

  void _repel(
    FALayoutAttr a,
    FALayoutAttr b,
    bool avoidOverlap, {
    bool symmetric = true,
  }) {
    var dx = a.position.x - b.position.x;
    var dy = a.position.y - b.position.y;
    var d2 = dx * dx + dy * dy;
    if (d2 == 0) {
      // 重合点没有单位方向，按序号生成确定且互为相反的微小偏移。
      final angle = (a._index + b._index) * _goldenAngle;
      final sign = a._index < b._index ? _epsilon : -_epsilon;
      dx = sign * cos(angle);
      dy = sign * sin(angle);
    }
    d2 = max(_epsilon * _epsilon, d2);
    final double factor;
    if (avoidOverlap) {
      final distance = sqrt(d2);
      final gap = distance - a._radius - b._radius;
      if (gap == 0) return;
      factor =
          (gap < 0 ? 100.0 : scalingRatio / gap) * a.mass * b.mass / distance;
    } else {
      factor = scalingRatio * a.mass * b.mass / d2;
    }
    final fx = dx * factor;
    final fy = dy * factor;
    a.force.x += fx;
    a.force.y += fy;
    if (symmetric) {
      b.force.x -= fx;
      b.force.y -= fy;
    }
  }

  double _move(_FACache<V, E> cache) {
    double swing = 0;
    double traction = 0;
    for (final a in cache.active) {
      final dx = a.force.x - a.oldForce.x;
      final dy = a.force.y - a.oldForce.y;
      final sx = a.force.x + a.oldForce.x;
      final sy = a.force.y + a.oldForce.y;
      a._swinging = sqrt(dx * dx + dy * dy);
      swing += a.mass * a._swinging;
      traction += a.mass * sqrt(sx * sx + sy * sy) / 2;
    }

    // 全局速度单步最多增长 50%，摆动越大的节点局部步长越小。
    final previous = cache.globalSpeed;
    var sg = previous > 0 ? previous : 1.0;
    if (swing > 0) {
      sg = jitterTolerance * traction / swing;
      if (previous > 0) sg = min(sg, previous * 1.5);
    }
    cache.globalSpeed = sg;

    double maxDistance = 0;
    for (final a in cache.active) {
      if (a._pinned) continue;
      final force = a.force.magnitude;
      final localSpeed = speed * sg / (1 + sg * sqrt(a._swinging));
      final step = min(localSpeed, cache.maxStep / max(force, _epsilon));
      a.position.x += step * a.force.x;
      a.position.y += step * a.force.y;
      maxDistance = max(maxDistance, step * force);
    }
    return maxDistance;
  }

  static double _getX(FALayoutAttr n) => n.position.x;
  static double _getY(FALayoutAttr n) => n.position.y;

  VisitResult _visitBH(
    QuadNode<FALayoutAttr> quad,
    double x0,
    double y0,
    double x1,
    double y1,
  ) {
    final a = _bhNode;
    if (!quad.isInternal) {
      for (
        QuadNode<FALayoutAttr>? leaf = quad;
        leaf != null;
        leaf = leaf.next
      ) {
        final b = leaf.data!;
        if (!identical(a, b)) _repel(a, b, false, symmetric: false);
      }
      return VisitResult.skipChildren;
    }
    final x = a.position.x;
    final y = a.position.y;
    if (x >= x0 && x < x1 && y >= y0 && y < y1) {
      return VisitResult.continueVisit;
    }
    final dx = x - quad.x;
    final dy = y - quad.y;
    final distSq = dx * dx + dy * dy;
    final width = x1 - x0;
    if (width * width < _theta2 * distSq) {
      final factor =
          scalingRatio * a.mass * quad.value / max(_epsilon * _epsilon, distSq);
      a.force.x += dx * factor;
      a.force.y += dy * factor;
      return VisitResult.skipChildren;
    }
    return VisitResult.continueVisit;
  }

  static VisitResult _prepareBH(
    QuadNode<FALayoutAttr> quad,
    double x0,
    double y0,
    double x1,
    double y1,
  ) {
    double mass = 0;
    double cx = 0;
    double cy = 0;

    if (quad.data != null) {
      QuadNode<FALayoutAttr>? leaf = quad;
      while (leaf != null) {
        final n = leaf.data!;
        final m = n.mass;
        mass += m;
        cx += n.position.x * m;
        cy += n.position.y * m;
        leaf = leaf.next;
      }
    }

    if (quad.isInternal) {
      for (int i = 0; i < 4; i++) {
        final child = quad[i];
        if (child != null && child.value > 0) {
          final m = child.value;
          mass += m;
          cx += child.x * m;
          cy += child.y * m;
        }
      }
    }

    quad.value = mass;
    if (mass > 0) {
      quad.x = cx / mass;
      quad.y = cy / mass;
    } else {
      quad.x = (x0 + x1) * 0.5;
      quad.y = (y0 + y1) * 0.5;
    }
    return VisitResult.continueVisit;
  }
}
