import 'dart:async';
import 'dart:ui';

import 'package:graviz/graviz.dart';

final class EmptyShape extends Shape {
  static final _shape = EmptyShape._();

  factory EmptyShape() {
    return _shape;
  }

  EmptyShape._();

  @override
  bool get supportsMorphFill => false;

  @override
  bool get supportsMorphStroke => false;

  @override
  Boundary get boundary => Boundary.zero;

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) => false;

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, double animateT) {}

  @override
  List<Curve?> get segments => const [];

  @override
  Path? getPath() => null;

  // 全局单例空图形禁止写入任何可变状态、着色器或边界版本，防止跨图表/跨元素污染
  @override
  set dash(List<double> v) {}

  @override
  set shaderRect(Rect? value) {}

  @override
  set alpha(double v) {}

  @override
  set rotation(Angle value) {}

  @override
  set translateX(double value) {}

  @override
  set translateY(double value) {}

  @override
  set transformOrigin(Offset? value) {}

  @override
  set scaleX(double v) {}

  @override
  set scaleY(double v) {}

  @override
  set fillStyleFilter(StyleFilter? value) {}

  @override
  set strokeStyleFilter(StyleFilter? value) {}

  @override
  set animationT(double? v) {}

  @override
  set pathWidth(double? v) {}

  @override
  set morphState(MorphState? value) {}

  @override
  set clipBox(Boundary? value) {}

  @override
  Shader? getFillShader(PaintStyle style, Rect r) => null;

  @override
  Shader? getStrokeShader(PaintStyle style, Rect r) => null;

  @override
  void bindMorphBoundsRevision(BoundsVersion? revision) {}

  @override
  // ignore: must_call_super
  void rebuild() {}

  @override
  // ignore: must_call_super
  void dispose() {}
}

final class EmptyShapeSpec extends ShapeSpec {
  const EmptyShapeSpec([super.name = 'empty']);

  @override
  FutureOr<Shape> build(MarkView<Mark<dynamic>> view, ShapeDesc desc) {
    return EmptyShape();
  }
}
