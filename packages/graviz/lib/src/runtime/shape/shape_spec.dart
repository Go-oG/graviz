import 'dart:async';

import 'package:graviz/graviz.dart';

typedef ShapeBuilder = FutureOr<Shape?> Function(MarkView view, ShapeSpec spec, ShapeDesc desc);

ShapeBuilder constShapeBuilder(ShapeSpec type) {
  return ((MarkView view, ShapeSpec type, ShapeDesc desc) async {
    return await type.build(view, desc);
  });
}

abstract class ShapeSpec {
  static const circle = CircleShapeSpec();
  static const positive = PositionShapeSpec();
  static const prism = PrismShapeSpec();
  static const rect = RectShapeSpec();
  static const rrect = RectShapeSpec.radius(Corner.all(8));
  static const funnel = FunnelShapeSpec();
  static const star = StarShapeSpec();
  static const triangle = TriangleShapeSpec();
  static const link = EmptyShapeSpec('link');
  static const connector = EmptyShapeSpec("connector");

  static const kNormalList = [circle, rect, positive, prism, rrect, funnel, star, triangle];

  final String name;

  final Map<String, Object?> attr;

  const ShapeSpec(this.name, {this.attr = const {}});

  FutureOr<Shape> build(MarkView view, ShapeDesc desc);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is ShapeSpec && runtimeType == other.runtimeType && name == other.name;

  @override
  int get hashCode => name.hashCode;

  ShapeBuilder get asBuilder {
    return constShapeBuilder(this);
  }
}
