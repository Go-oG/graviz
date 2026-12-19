import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

final class MoveAxis<D> {
  final double Function(Offset delta) change;
  final double Function(double change) value;
  final Normalized Function(double change) position;
  final PointWriteMove<D> write;

  MoveAxis(this.change, this.value, this.position, this.write);

  static MoveAxis<T>? build<T>(
    MarkView view,
    Datum datum,
    Offset start,
    PointMoveRows<T> rows,
    Dim dim,
    PointDragEditInteraction<T> interaction,
  ) {
    final isX = dim == Dim.x;
    if (!interaction.allows(view, isX ? AxisDim.x : AxisDim.y)) return null;
    final update = isX ? interaction.updateX : interaction.updateY;
    final binding = isX ? view.xBinding : view.yBinding;
    if (binding == null || binding.encoder is! FieldEncoder) return null;
    final scale = view.context.scaleManager.getBy(binding);
    if (scale is! ContinuousScale<num, num>) return null;
    final pos = PositionPicker.pick(datum, scale, isX: isX);
    if (pos == null) return null;
    final anchor = scale.invert(pos.value);
    if (anchor == null || !anchor.isFinite) return null;
    final project = _projection(
      view,
      datum,
      binding,
      start,
      interaction.allows(view, isX ? AxisDim.y : AxisDim.x),
    );
    if (project == null) return null;
    final writer = rows.writer(view, datum, binding, update, interaction.minValue, interaction.maxValue);
    if (writer == null) return null;
    return MoveAxis(
      (delta) {
        final shift = project(delta);
        if (shift.abs() < 1e-12) return 0;
        final value = scale.invert(pos.value + shift);
        if (value == null || !value.isFinite) return double.nan;
        return writer.limit((value - anchor).toDouble());
      },
      writer.value,
      (change) => Normalized(scale.map(anchor + change)?.toDouble() ?? pos.value),
      writer.write,
    );
  }

  static double Function(Offset)? _projection(
    MarkView view,
    Datum datum,
    ScaleBinding binding,
    Offset start,
    bool both,
  ) {
    final coord = view.coord;
    final isX = binding.isXPos;
    final axis = coord.visualAxisOfBinding(binding);
    if (coord is BasicPolarView && axis == AxisDim.angle) {
      if (coord is HelixCoordView) return null;
      final center = coord.coordCenter;
      final sweep = coord.pixelOf(binding, Normalized.one) - coord.pixelOf(binding, Normalized.zero);
      if (sweep.abs() < 1e-9) return null;
      var previous = start - center;
      var angle = 0.0;
      final minRadius2 = coord is ThetaCoordView ? 64.0 : 1e-6;
      return (delta) {
        final point = start + delta - center;
        if (point.distanceSquared > minRadius2) {
          if (previous.distanceSquared > 1e-6) {
            angle += (point.direction - previous.direction + math.pi) % (2 * math.pi) - math.pi;
          }
          previous = point;
        }
        return angle / sweep;
      };
    }

    // 在内容坐标中投影累计位移。端点由坐标系生成，包含转置、翻转、缩放和极径方向。
    final xb = view.xBinding;
    final yb = view.yBinding;
    if (xb == null || yb == null || coord is CalendarCoordView || coord is CustomCoordView) return null;
    if (coord is GridCoordView && coord.coord.transform.isNotEmpty) {
      // 旋转、鱼眼等变换要在实际图元位置做逆变换，不能按整条轴的长度线性估算。
      final x = PositionPicker.pick(datum, view.context.scaleManager.getBy(xb), isX: true);
      final y = PositionPicker.pick(datum, view.context.scaleManager.getBy(yb), isX: false);
      if (x == null || y == null) return null;
      final origin = coord.pixelPosOf(xb, x, yb, y);
      double normalized(Offset point) {
        final data = coord.normalizeOf(xb, point.dx, yb, point.dy);
        return isX ? data.dx.value : data.dy.value;
      }

      final base = normalized(origin);
      return (delta) => normalized(origin + delta) - base;
    }
    final other = isX ? yb : xb;
    final otherScale = view.context.scaleManager.getBy(other);
    if (coord is PolarCoordView && both) {
      // 同时编辑极角和极径时，绕圆心移动应保持半径不变。
      final vector = start - coord.coordCenter;
      final length = coord.pixelOf(binding, Normalized.one) - coord.pixelOf(binding, Normalized.zero);
      if (length.abs() < 1e-9) return null;
      return (delta) => ((vector + delta).distance - vector.distance) / length;
    }
    final fixed = PositionPicker.pick(datum, otherScale, isX: !isX);
    if (fixed == null) return null;
    Offset pixel(Normalized t) => coord.pixelPosOf(xb, isX ? t : fixed, yb, isX ? fixed : t);
    final vector = pixel(Normalized.one) - pixel(Normalized.zero);
    final length2 = vector.distanceSquared;
    if (!length2.isFinite || length2 < 1e-9) return null;
    return (delta) => (delta.dx * vector.dx + delta.dy * vector.dy) / length2;
  }
}
