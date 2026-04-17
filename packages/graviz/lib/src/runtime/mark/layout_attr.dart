import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

abstract class LayoutAttr implements Disposable {
  Offset? layoutOffset;

  LayoutAttr();

  ///在构建 Shape 前创建布局边界
  Boundary? createBoundary(MarkView view) => null;

  @protected
  Offset offsetPosition(Offset position) {
    final offset = layoutOffset;
    return offset == null ? position : position + offset;
  }

  @protected
  Boundary offsetBoundary(Boundary boundary) {
    final offset = layoutOffset;
    return offset == null ? boundary : boundary.translate(offset.dx, offset.dy);
  }

  /// 返回是否已复用现有图形更新几何，自定义属性默认重新构建
  bool updateShapePosition(MarkView view, MarkElement element) => false;

  void updateNode(Object obj) {}

  @override
  void dispose() {}

  FutureOr<Shape> toShape(
    MarkView view,
    MarkElement element,
    ShapeSpec shapeType,
    LineStyle lineStyle,
    List<double> dash,
  );
}

final class NoneLayoutAttr extends LayoutAttr {
  static final none = NoneLayoutAttr();

  NoneLayoutAttr();

  @override
  FutureOr<Shape> toShape(
    MarkView view,
    MarkElement element,
    ShapeSpec shapeType,
    LineStyle lineStyle,
    List<double>? dash,
  ) {
    return EmptyShape();
  }
}

abstract class OffsetLayoutAttr extends LayoutAttr {
  double? _x;

  double? _y;

  double get x => _x!;

  set x(double v) => _x = v;

  double get y => _y!;

  set y(double v) => _y = v;

  Offset get center => Offset(x, y);

  bool get hasPosition => _x != null && _y != null;

  OffsetLayoutAttr();

  Normalized get normalizedX => Normalized(x);

  Normalized get normalizedY => Normalized(y);
}

class PathLayoutAttr extends LayoutAttr {
  PathLayoutAttr();

  Path? path;

  @override
  Boundary? createBoundary(MarkView view) {
    final path = this.path;
    return path == null ? null : offsetBoundary(RectBoundary.fromRect(path.getBounds()));
  }

  @override
  FutureOr<Shape> toShape(
    MarkView view,
    MarkElement element,
    ShapeSpec shapeType,
    LineStyle lineStyle,
    List<double> dash,
  ) {
    final p = path;
    if (p == null) {
      return EmptyShape();
    }
    final offset = layoutOffset;
    if (offset == null) {
      return PathShape(p, false);
    }
    return PathShape(p.shift(offset), false);
  }
}

abstract class ComposeLayoutAttr extends LayoutAttr {
  double? x;
  double? y;
  Normalized? normalizedX;
  Normalized? normalizedY;

  @protected
  Offset? positionOf(MarkView view) {
    if (x == null && y == null) {
      final position = view.positionOf(normalizedX, normalizedY);
      return position == null ? null : offsetPosition(position);
    }
    final px = x ?? view.pixelOf(normalizedX, isX: true);
    final py = y ?? view.pixelOf(normalizedY, isX: false);
    if (px == null || py == null) {
      return null;
    }
    return offsetPosition(Offset(px, py));
  }
}
