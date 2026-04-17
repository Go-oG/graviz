import 'dart:async';
import 'dart:ui';

import 'package:graviz/graviz.dart';

class CustomShape extends Shape {
  @override
  bool get supportsPathMorph => false;

  final Size shapeSize;
  final Offset position;
  final VoidFun5<Canvas2, Boundary?, PaintStyle, double, Size> drawCall;

  CustomShape({required this.drawCall, required this.shapeSize, required this.position});

  @override
  late final Boundary boundary = RectBoundary.fromCenter(
    center: position,
    width: shapeSize.width,
    height: shapeSize.height,
  );

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) => boundary.contains(point, accuracy: accuracy);

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, double animateT) {
    drawCall.call(canvas, viewport, style, animateT, shapeSize);
  }

  @override
  List<Curve?> get segments => const [];

  @override
  Path? lerp(covariant CustomShape end, double t) => null;
}

class DynamicShapeSpec extends ShapeSpec {
  final DynamicDrawFun callFun;
  final Duration duration;
  final LoopAnimMode mode;
  final int fps;

  DynamicShapeSpec({
    required this.callFun,
    this.duration = const Duration(seconds: 1),
    this.mode = LoopAnimMode.restart,
    this.fps = -1,
  }) : super('customDynamicShape');

  @override
  FutureOr<Shape> build(MarkView<Mark<dynamic>> view, ShapeDesc desc) {
    final rect = desc.boundary.asRect;
    return CustomDynamicShape.of(
      this,
      context: view.context,
      repaint: () => view.repaint(dirty: [rect]),
      rect: rect,
      dash: desc.dash,
    );
  }
}

typedef DynamicDrawFun =
    Object? Function(
      Canvas2 canvas,
      Boundary? viewport,
      PaintStyle style,
      double animateT,
      Rect position,
      Object? lastFrame,
    );

class CustomDynamicShape extends AnimShape {
  final Rect rect;
  final DynamicDrawFun callFun;

  Object? lastFrame;

  CustomDynamicShape({
    required this.rect,
    required this.callFun,
    required super.context,
    required super.repaint,
    required super.duration,
    super.mode,
    super.dash,
    super.fps,
  });

  CustomDynamicShape.of(
    DynamicShapeSpec type, {
    required this.rect,
    required super.context,
    required super.repaint,
    super.dash,
  }) : callFun = type.callFun,
       super(duration: type.duration, mode: type.mode, fps: type.fps);

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) => rect.contains2(point, epsilon: accuracy);

  @override
  Boundary onBoundary() => RectBoundary.fromRect(rect);

  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, double animateT) {
    lastFrame = callFun(canvas, viewport, style, animateT, rect, lastFrame);
  }
}
