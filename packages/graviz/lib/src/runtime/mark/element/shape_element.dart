import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

class ShapeElement extends Element {
  static final _boundsRevisions = Expando<BoundsVersion>();
  BoundsVersion? _boundsRevision;
  int _styleVersion = 0;

  /// 按过渡任务 (owner) 记录暂留的起始图形，支持多轮异步布局重叠持有同一或不同图形
  Map<Object, Shape>? _retainedShapes;

  /// 不增加 Context 接口要求，边界版本按图表实例隔离
  BoundsVersion get morphBoundsRevision => _boundsRevision ??= _boundsRevisions[context] ??= BoundsVersion();

  int get styleVersion => _styleVersion;

  ///通常用于第三方视图 标识是否被移除
  bool removed = false;

  Shape _shape = EmptyShape();

  PaintStyle _style = PaintStyle.empty;

  PaintStyle get style => _style;

  set style(PaintStyle value) {
    _style = value;
    _styleVersion++;
    morphBoundsRevision.invalidate();
  }

  ShapeElement({required super.context});

  @override
  Boundary get boundary => _shape.boundary;

  Shape get shape => _shape;

  set shape(Shape s) {
    if (identical(_shape, s)) {
      return;
    }
    if (!_isShapeRetained(_shape)) {
      _shape.dispose();
    }
    _shape = s;
    if (s is! EmptyShape) s.bindMorphBoundsRevision(morphBoundsRevision);
    morphBoundsRevision.invalidate();
  }

  bool _isShapeRetained(Shape shape) {
    final retained = _retainedShapes;
    if (retained == null || retained.isEmpty) {
      return false;
    }
    for (final s in retained.values) {
      if (identical(s, shape)) {
        return true;
      }
    }
    return false;
  }

  /// 按过渡任务 [owner] 暂留起始图形，避免 onLayout 替换 shape 或重叠异步布局将其提前释放
  @internal
  void retainTransitionShape(Object owner, Shape shape) {
    if (shape is EmptyShape) {
      return;
    }
    final retained = _retainedShapes ??= Map<Object, Shape>.identity();
    final previous = retained[owner];
    if (identical(previous, shape)) {
      return;
    }
    retained[owner] = shape;
    if (previous != null && !identical(previous, _shape) && !_isShapeRetained(previous)) {
      previous.dispose();
    }
  }

  /// 过渡任务 [owner] 结束或取消后解除持有；仅在不再被其他过渡任务和当前 [shape] 使用时释放
  @internal
  void releaseTransitionShape(Object owner, Shape shape) {
    final retained = _retainedShapes;
    if (retained == null) {
      return;
    }
    final existing = retained[owner];
    if (!identical(existing, shape)) {
      return;
    }
    retained.remove(owner);
    if (retained.isEmpty) {
      _retainedShapes = null;
    }
    if (shape is! EmptyShape && !identical(shape, _shape) && !_isShapeRetained(shape)) {
      shape.dispose();
    }
  }

  @override
  void draw(Canvas2 canvas, [Boundary? viewPort]) {
    if (removed) {
      return;
    }
    _shape.draw(canvas, viewPort, style);
  }

  @override
  void dispose() {
    final retained = _retainedShapes;
    _retainedShapes = null;
    if (retained != null && retained.isNotEmpty) {
      final disposed = Set<Shape>.identity();
      for (final s in retained.values) {
        if (!identical(s, _shape) && disposed.add(s)) {
          s.dispose();
        }
      }
    }
    _shape.dispose();
    _shape = EmptyShape();
    morphBoundsRevision.invalidate();
    super.dispose();
  }

  @override
  bool contains(Offset offset, {double accuracy = 1e-9}) => shape.contains(offset, accuracy: accuracy);
}
