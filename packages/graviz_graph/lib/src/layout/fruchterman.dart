// Adapted from https://github.com/antvis/layout/tree/v5/src/algorithm/fruchterman
//
// MIT License
//
// Copyright (c) 2018 Alipay.inc
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all
// copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.

import 'dart:math';
import 'dart:ui';

import 'package:graviz/graviz.dart';

import '../core/dynamic_layout.dart';
import '../core/runtime.dart';
import '../core/static_layout.dart';
import '../graph_view.dart';

/// 对本轮有位移的节点统计最大、最小或平均移动距离
enum DistanceThresholdMode { max, min, mean }

typedef FruchtermanRuntime<V, E> =
    GraphLayoutRuntime<V, E, FruchtermanLayoutAttr, LineLayoutAttr>;

/// Fruchterman-Reingold 力导向布局，按 AntV Layout v5 的顺序逐对计算斥力
///
/// 默认使用视图尺寸 Map 类型的节点数据可提供 x、y、z 初始坐标及
/// fx、fy、fz 固定坐标 已有布局位置优先于初始坐标，缺失的坐标随机生成
/// 每轮计算复杂度为 O(V² + E)，节点尺寸和边权不参与受力计算
class FruchtermanLayout<V, E>
    extends
        DynamicGraphLayout<
          FruchtermanSimulation,
          V,
          E,
          FruchtermanLayoutAttr,
          LineLayoutAttr
        > {
  FruchtermanLayout({
    this.center = const [Num.half, Num.half],
    this.width,
    this.height,
    this.dimensions = 2,
    this.gravity = 10,
    this.speed = 5,
    this.clustering = false,
    this.clusterGravity = 10,
    this.nodeClusterBy,
    this.initialPosFun,
    this.fixedPosFun,
    this.seed,
    this.minMovement = 0,
    this.distanceThresholdMode = DistanceThresholdMode.max,
    super.maxIterations = 1000,
    super.fpsRatio,
    super.maxFrameBudget,
    super.maxLayoutDuration,
    super.nodeSizeFun,
    super.sort,
  }) : assert(dimensions == 2 || dimensions == 3),
       assert(center.length == 2 || center.length == 3),
       assert(speed >= 0),
       assert(minMovement >= 0);

  /// 支持绝对坐标和相对画布的比例，第三维默认为 0
  final List<Num> center;
  final double? width;
  final double? height;

  /// 设为 3 时，z 参与受力和限速，画布显示 x、y 投影
  final int dimensions;
  final double gravity;

  /// 单步位移上限为 sqrt(width * height) / 10 * (speed / 800)
  final double speed;
  final bool clustering;
  final double clusterGravity;

  /// 启用聚类时按此回调分组，默认读取节点数据中的 cluster 字段
  final Object? Function(Vertex<V> node)? nodeClusterBy;
  final Offset? Function(Vertex<V> node)? initialPosFun;
  final Offset? Function(Vertex<V> node)? fixedPosFun;
  final int? seed;
  final double minMovement;
  final DistanceThresholdMode distanceThresholdMode;

  @override
  LineLayoutAttr buildEdgeAttr(Edge<E> edge) => EdgeLineAttr<V, E>();

  @override
  FruchtermanLayoutAttr buildVertexAttr(LeafElement ele, Vertex<V> vertex) =>
      FruchtermanLayoutAttr(vertex.id, getNodeSize(ele, vertex));

  static double? _number(Object? value) =>
      value is num && value.isFinite ? value.toDouble() : null;

  Offset? _preset(Vertex<V> node) {
    if (fixedPosFun != null) return fixedPosFun!(node);
    final data = node.data;
    if (data is! Map) return null;
    final x = _number(data['fx']);
    final y = _number(data['fy']);
    return x != null && y != null ? Offset(x, y) : null;
  }

  @override
  bool isNodePinned(FruchtermanRuntime<V, E> runtime, Vertex<V> node) =>
      super.isNodePinned(runtime, node) ||
      (!runtime.releasedPins.contains(node.id) && _preset(node) != null);

  @override
  bool unpinNode(FruchtermanRuntime<V, E> runtime, Vertex<V> node) {
    final removed = super.unpinNode(runtime, node);
    if (_preset(node) != null) {
      return runtime.releasedPins.add(node.id) || removed;
    }
    return removed;
  }

  @override
  void dragNode(
    GraphView<V, E> view,
    FruchtermanRuntime<V, E> runtime,
    Vertex<V> node,
    Offset position,
  ) {
    // 拖拽预设固定点后，后续布局继续使用用户指定的位置
    if (isNodePinned(runtime, node)) {
      runtime.pinnedPositions[node.id] = position;
    }
    super.dragNode(view, runtime, node, position);
  }

  @override
  FruchtermanSimulation onBuildTickData(
    CoreMarkView view,
    FruchtermanRuntime<V, E> layout,
  ) {
    final size = view.size;
    double extent(double value) => value.isFinite && value > 0 ? value : 300;
    final w = extent(width ?? size.width);
    final h = extent(height ?? size.height);
    final depth = min(w, h);
    final origin = (
      x: center[0].resolve(w),
      y: center[1].resolve(h),
      z: dimensions == 3 && center.length == 3 ? center[2].resolve(depth) : 0.0,
    );

    final nodes = layout.vertexNodeMap.keys.toList();
    sortIfNeed(nodes);
    final random = Random(seed);
    final byId = <String, FruchtermanLayoutAttr>{};
    final groups = <Object?, List<FruchtermanLayoutAttr>>{};
    for (final node in nodes) {
      final attr = layout[node];
      final raw = node.data;
      final data = raw is Map ? raw : null;
      if (nodes.length == 1) {
        attr.x = origin.x;
        attr.y = origin.y;
        attr.z = origin.z;
      } else {
        final initial = attr.hasPosition
            ? attr.center
            : initialPosFun?.call(node);
        attr.x =
            _number(initial?.dx) ??
            _number(data?['x']) ??
            random.nextDouble() * w;
        attr.y =
            _number(initial?.dy) ??
            _number(data?['y']) ??
            random.nextDouble() * h;
        attr.z = dimensions == 3
            ? _number(attr.z) ??
                  _number(data?['z']) ??
                  random.nextDouble() * depth
            : 0;
      }
      attr._preset = _preset(node);
      attr._fixedZ = dimensions == 3 ? _number(data?['fz']) : null;
      attr._syncPin(layout.pinnedPositions, layout.releasedPins);
      byId[node.id] = attr;
      if (clustering) {
        final key = nodeClusterBy != null
            ? nodeClusterBy!(node)
            : data?['cluster'];
        (groups[key] ??= []).add(attr);
      }
    }

    final links = <(FruchtermanLayoutAttr, FruchtermanLayoutAttr)>[];
    for (final edge in layout.unmodifiedEdges) {
      final a = byId[edge.from];
      final b = byId[edge.to];
      if (a != null && b != null && a != b) links.add((a, b));
    }
    return FruchtermanSimulation._(
      this,
      w * h,
      origin,
      byId.values.toList(growable: false),
      links,
      groups.values,
    );
  }

  @override
  HandleResult onTickLayout(
    CoreMarkView view,
    FruchtermanRuntime<V, E> layout,
    int tickIndex,
    double deltaTime,
    FruchtermanSimulation tickData,
  ) {
    if (!identical(view.renderData, layout) ||
        tickData._nodes.length <= 1 ||
        tickIndex >= maxIterations) {
      return HandleResult.stopped;
    }
    final distance = tickData._step(
      layout.pinnedPositions,
      layout.releasedPins,
    );
    return distance <= minMovement || tickIndex + 1 >= maxIterations
        ? HandleResult.stopped
        : HandleResult.continuance;
  }
}

/// 节点保留模拟坐标和本轮位移，渲染和拖拽沿用矩形布局的坐标系
class FruchtermanLayoutAttr extends Rect2LayoutAttr {
  FruchtermanLayoutAttr(this.id, Size size)
    : super(width: size.width, height: size.height);

  final String id;
  double z = double.nan;
  double _dx = 0, _dy = 0, _dz = 0;
  bool _fixed = false;
  Offset? _preset;
  double? _fixedZ;

  void _syncPin(Map<String, Offset> pins, Set<String> released) {
    final pin = pins[id] ?? (released.contains(id) ? null : _preset);
    _fixed = pin != null;
    if (pin == null) return;
    x = pin.dx - (layoutOffset?.dx ?? 0);
    y = pin.dy - (layoutOffset?.dy ?? 0);
    z = _fixedZ ?? z;
  }
}

/// 一次布局内复用的节点、边、聚类和力系数
class FruchtermanSimulation {
  FruchtermanSimulation._(
    FruchtermanLayout layout,
    double area,
    this._center,
    this._nodes,
    this._links,
    this._groups,
  ) : _is3D = layout.dimensions == 3,
      _mode = layout.distanceThresholdMode,
      _k2 = area / (_nodes.length + 1),
      _maxStep = sqrt(area) / 10 * (layout.speed / 800) {
    _k = sqrt(_k2);
    _gravity = 0.01 * _k * layout.gravity;
    _clusterGravity = _k * layout.clusterGravity;
  }

  final List<FruchtermanLayoutAttr> _nodes;
  final List<(FruchtermanLayoutAttr, FruchtermanLayoutAttr)> _links;
  final Iterable<List<FruchtermanLayoutAttr>> _groups;
  final ({double x, double y, double z}) _center;
  final bool _is3D;
  final DistanceThresholdMode _mode;
  final double _k2, _maxStep;
  late final double _k, _gravity, _clusterGravity;

  double _step(Map<String, Offset> pins, Set<String> released) {
    var movable = false;
    for (final node in _nodes) {
      node._syncPin(pins, released);
      if (node._fixed) continue;
      movable = true;
      node._dx = node._dy = node._dz = 0;
    }
    if (!movable || _maxStep == 0) return 0;

    for (var i = 0; i < _nodes.length; i++) {
      final a = _nodes[i];
      for (var j = i + 1; j < _nodes.length; j++) {
        final b = _nodes[j];
        if (a._fixed && b._fixed) continue;
        final x = a.x - b.x;
        final y = a.y - b.y;
        final z = _is3D ? a.z - b.z : 0.0;
        final squared = x * x + y * y + z * z;
        if (squared == 0) {
          // v5 对重合点使用固定方向，分母取 1
          _applyPair(a, b, 0.01, 0.01, _is3D ? 0.01 : 0, _k2);
        } else {
          _applyPair(a, b, x, y, z, _k2 / squared);
        }
      }
    }
    for (final (a, b) in _links) {
      if (a._fixed && b._fixed) continue;
      final x = b.x - a.x;
      final y = b.y - a.y;
      final z = _is3D ? b.z - a.z : 0.0;
      final length = sqrt(x * x + y * y + z * z);
      if (length > 0) _applyPair(a, b, x, y, z, length / _k);
    }
    for (final group in _groups) {
      _attractCluster(group);
    }
    return _move();
  }

  // 一端固定时，将该端的位移也分配给可移动的一端
  static void _applyPair(
    FruchtermanLayoutAttr a,
    FruchtermanLayoutAttr b,
    double x,
    double y,
    double z,
    double factor,
  ) {
    if (a._fixed || b._fixed) factor *= 2;
    final dx = x * factor;
    final dy = y * factor;
    final dz = z * factor;
    if (!a._fixed) {
      a._dx += dx;
      a._dy += dy;
      a._dz += dz;
    }
    if (!b._fixed) {
      b._dx -= dx;
      b._dy -= dy;
      b._dz -= dz;
    }
  }

  void _attractCluster(List<FruchtermanLayoutAttr> group) {
    if (group.length <= 1) return;
    double cx = 0, cy = 0, cz = 0;
    for (final node in group) {
      cx += node.x;
      cy += node.y;
      cz += node.z;
    }
    cx /= group.length;
    cy /= group.length;
    cz /= group.length;
    for (final node in group) {
      if (node._fixed) continue;
      final x = node.x - cx;
      final y = node.y - cy;
      final z = _is3D ? node.z - cz : 0.0;
      final distance = sqrt(x * x + y * y + z * z);
      if (distance == 0) continue;
      node._dx -= _clusterGravity * x / distance;
      node._dy -= _clusterGravity * y / distance;
      node._dz -= _clusterGravity * z / distance;
    }
  }

  double _move() {
    double largest = 0, smallest = double.infinity, sum = 0;
    var count = 0;
    for (final node in _nodes) {
      if (node._fixed) continue;
      final dx = node._dx - _gravity * (node.x - _center.x);
      final dy = node._dy - _gravity * (node.y - _center.y);
      final dz = _is3D ? node._dz - _gravity * (node.z - _center.z) : 0.0;
      final length = sqrt(dx * dx + dy * dy + dz * dz);
      if (length == 0) continue;
      final step = min(length, _maxStep);
      final scale = step / length;
      node.x += dx * scale;
      node.y += dy * scale;
      if (_is3D) node.z += dz * scale;
      largest = max(largest, step);
      smallest = min(smallest, step);
      sum += step;
      count++;
    }
    if (count == 0) return 0;
    return switch (_mode) {
      DistanceThresholdMode.max => largest,
      DistanceThresholdMode.min => smallest,
      DistanceThresholdMode.mean => sum / count,
    };
  }
}
