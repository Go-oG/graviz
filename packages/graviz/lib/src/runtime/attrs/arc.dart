import 'dart:async';
import 'dart:ui';

import 'package:graviz/graviz.dart';

class ArcLayoutAttr extends LayoutAttr {
  ArcLayoutAttr();
  Angle startAngle = Angle.zero;
  Angle sweepAngle = Angle.zero;
  double ir = 0;
  double or = 0;
  double corner = 0;
  Angle padAngle = Angle.zero;
  Offset center = Offset.zero;
  double? maxRadius;

  Angle get endAngle => startAngle + sweepAngle;

  @override
  FutureOr<Shape> toShape(MarkView view, MarkElement element, ShapeSpec shapeType, LineStyle lineStyle, dash) {
    return ArcShape(
      startAngle: startAngle,
      sweepAngle: sweepAngle,
      innerRadius: ir,
      outRadius: or,
      cornerRadius: corner,
      padAngle: padAngle,
      center: center,
      padRadius: maxRadius,
      dash: dash,
    );
  }
}
