import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

abstract class StaticGraphLayout<
  RV,
  RE,
  VL extends LayoutAttr,
  EL extends LayoutAttr
>
    extends GraphLayout<RV, RE, VL, EL>
    with
        StaticLayoutMixin<
          Graph<RV, RE>,
          Vertex<RV>,
          Edge<RE>,
          GraphLayoutRuntime<RV, RE, VL, EL>
        > {
  StaticGraphLayout({super.nodeSizeFun, super.nodeSpaceFun, super.sort});

  @override
  bool get isDynamicLayout => false;
}

abstract class RectStaticGraphLayout<V, E>
    extends StaticGraphLayout<V, E, Rect2LayoutAttr, LineLayoutAttr> {
  RectStaticGraphLayout({super.nodeSizeFun, super.nodeSpaceFun, super.sort});

  @override
  LineLayoutAttr buildEdgeAttr(Edge<E> edge) => EdgeLineAttr<V, E>();

  @override
  Rect2LayoutAttr buildVertexAttr(ele, Vertex<V> vertex) =>
      Rect2LayoutAttr.fromSize(size: getNodeSize(ele, vertex));
}

class EdgeLineAttr<V, E> extends LineLayoutAttr {
  GraphLayoutRuntime<V, E, LayoutAttr, LayoutAttr>? _cachedRuntime;
  GraphLayout<V, E, LayoutAttr, LayoutAttr>? _cachedLayout;
  Edge<E>? _cachedEdge;
  Vertex<V>? _source;
  Vertex<V>? _target;
  LeafElement? _sourceEle;
  LeafElement? _targetEle;
  bool _useFastRectPath = false;

  static Type _typeOf<T>() => T;

  /// 仅当布局精确为未重写 [GraphLayout.nodeDragPosition] 的内置矩形布局时启用免查表快路径
  static bool _isDefaultRectDragLayout<V, E>(
    GraphLayout<V, E, LayoutAttr, LayoutAttr> layout,
  ) {
    final type = layout.runtimeType;
    return type == _typeOf<GCircularLayout<V, E>>() ||
        type == _typeOf<GConcentricLayout<V, E>>() ||
        type == _typeOf<GraphGridLayout<V, E>>() ||
        type == _typeOf<GSnakeLayout<V, E>>() ||
        type == _typeOf<GraphMDSLayout<V, E>>() ||
        type == _typeOf<GRandomLayout<V, E>>() ||
        type == _typeOf<GraphForceDirectedLayout<V, E>>() ||
        type == _typeOf<GRadialLayout<V, E>>() ||
        type == _typeOf<GRandomGeneLayout<V, E>>();
  }

  void _ensureCache(
    GraphLayoutRuntime<V, E, LayoutAttr, LayoutAttr> runtime,
    GraphLayout<V, E, LayoutAttr, LayoutAttr> layout,
    Edge<E> edge,
  ) {
    if (identical(_cachedRuntime, runtime) &&
        identical(_cachedLayout, layout) &&
        identical(_cachedEdge, edge)) {
      return;
    }
    _cachedRuntime = runtime;
    _cachedLayout = layout;
    _cachedEdge = edge;
    _useFastRectPath = _isDefaultRectDragLayout<V, E>(layout);
    final source = runtime.data.vertexOfNull(edge.from);
    final target = runtime.data.vertexOfNull(edge.to);
    _source = source;
    _target = target;
    _sourceEle = source == null ? null : runtime.element(source);
    _targetEle = target == null ? null : runtime.element(target);
  }

  static Offset? _offsetOfRectAttr(Rect2LayoutAttr attr) {
    if (!attr.hasPosition) return null;
    final x = attr.x;
    final y = attr.y;
    if (!x.isFinite || !y.isFinite) return null;
    final off = attr.layoutOffset;
    if (off == null) return Offset(x, y);
    final dx = x + off.dx;
    final dy = y + off.dy;
    return dx.isFinite && dy.isFinite ? Offset(dx, dy) : null;
  }

  bool _resolveEndpoints(
    MarkView view,
    MarkElement element,
    void Function(Offset start, Offset end) onValid,
  ) {
    if (view is! GraphView<V, E> ||
        element is! GraphEdgeElement<E, LayoutAttr>) {
      return false;
    }
    final runtime = view.renderData;
    if (runtime == null) return false;

    final layout = view.graphLayout;
    _ensureCache(runtime, layout, element.edge);
    final sourceEle = _sourceEle;
    final targetEle = _targetEle;
    if (sourceEle == null || targetEle == null) return false;

    final Offset? start;
    final Offset? end;
    if (_useFastRectPath) {
      final sRaw = sourceEle.attr;
      final tRaw = targetEle.attr;
      if (sRaw.runtimeType == Rect2LayoutAttr &&
          tRaw.runtimeType == Rect2LayoutAttr) {
        start = _offsetOfRectAttr(sRaw as Rect2LayoutAttr);
        end = _offsetOfRectAttr(tRaw as Rect2LayoutAttr);
      } else {
        start = layout.nodeDragPosition(runtime, _source!);
        end = layout.nodeDragPosition(runtime, _target!);
      }
    } else {
      start = layout.nodeDragPosition(runtime, _source!);
      end = layout.nodeDragPosition(runtime, _target!);
    }
    if (start == null || end == null || start == end) return false;
    onValid(start, end);
    return true;
  }

  @override
  Shape toShape(
    MarkView view,
    MarkElement element,
    ShapeSpec shapeType,
    LineStyle lineStyle,
    List<double> dash,
  ) {
    Shape shape = EmptyShape();
    _resolveEndpoints(view, element, (start, end) {
      shape = LineShape(start, end, dash: dash);
    });
    return shape;
  }

  @override
  bool updateShapePosition(MarkView view, MarkElement element) {
    final shape = element.shape;
    if (shape is! LineShape) return false;
    if (view is! GraphView<V, E> ||
        element is! GraphEdgeElement<E, LayoutAttr>) {
      return false;
    }
    final runtime = view.renderData;
    if (runtime == null) return false;

    final layout = view.graphLayout;
    _ensureCache(runtime, layout, element.edge);
    final sourceEle = _sourceEle;
    final targetEle = _targetEle;
    if (sourceEle == null || targetEle == null) return false;

    if (_useFastRectPath) {
      final sRaw = sourceEle.attr;
      final tRaw = targetEle.attr;
      if (sRaw.runtimeType == Rect2LayoutAttr &&
          tRaw.runtimeType == Rect2LayoutAttr) {
        final start = _offsetOfRectAttr(sRaw as Rect2LayoutAttr);
        final end = _offsetOfRectAttr(tRaw as Rect2LayoutAttr);
        if (start == null || end == null || start == end) return false;
        shape.updateGeometry(start, end);
        return true;
      }
    }

    final start = layout.nodeDragPosition(runtime, _source!);
    final end = layout.nodeDragPosition(runtime, _target!);
    if (start == null || end == null || start == end) return false;
    shape.updateGeometry(start, end);
    return true;
  }
}
