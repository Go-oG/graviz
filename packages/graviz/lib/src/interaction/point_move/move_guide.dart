import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

/// 起手时取出相邻顶点或分段边界，移动时不再查找图元，也不改变原图形
final class MoveGuide {
  final Offset Function(Normalized? x, Normalized? y) position;
  final Path Function(Offset point) outline;

  MoveGuide(this.position, this.outline);

  PointPreview draw(Offset point, String label) => (point: point, path: outline(point), label: label);

  /// 计算饼图扇区指定归一化角度处的外沿全局坐标。
  static Offset pieOuterEdgeGlobal(
    ThetaCoordView coord,
    MarkView view,
    NormalizedArcAttr arc,
    Normalized normalizedAngle,
  ) {
    final angle = coord.angleAt(normalizedAngle).radians;
    final local = coord.coordCenter + Offset.fromDirection(angle, coord.radius.atT(arc.outerRadius));
    return view.localToGlobal(local, includeScroll: true);
  }

  static MoveGuide build(
    MarkView view,
    Datum datum,
    Offset start,
    List<Mark> marks,
    int? selectedRow, {
    required AxisDim axis,
  }) {
    final coord = view.coord;
    final index = selectedRow ?? datum.rowData.index;
    final provider = view.mark.dataProvider;
    final x0 = PositionPicker.pick(datum, view.scaleOf(view.mark, Dim.x), isX: true);
    final y0 = PositionPicker.pick(datum, view.scaleOf(view.mark, Dim.y), isX: false);
    Offset global(Offset local) => view.localToGlobal(local, includeScroll: true);
    Offset position(Normalized? x, Normalized? y) {
      x ??= x0;
      y ??= y0;
      if (x == null || y == null) return start;
      return global(view.convert(x, y));
    }

    for (final plot in coord.markViews) {
      final mark = plot.mark;
      if (!identical(mark.dataProvider, provider) ||
          !plot.isInteractive ||
          (marks.isNotEmpty && !marks.contains(mark))) {
        continue;
      }
      if (mark is PathMark) {
        for (final group in plot.getAllElements().whereType<ElementGroup>()) {
          final leaves = group.elementList;
          final i = leaves.indexWhere((leaf) => leaf.datum.rowData.index == index);
          if (i < 0) continue;
          final closed = mark.closed ?? (coord is BasicPolarView && coord.coord.sweepAngle.isFull);
          Offset? neighbor(int j) {
            if (!closed && (j < 0 || j >= leaves.length)) return null;
            final attr = leaves[j % leaves.length].attr;
            if (attr is! OffsetLayoutAttr || !attr.hasPosition) return null;
            return plot.localToGlobal(plot.convert(attr.normalizedX, attr.normalizedY), includeScroll: true);
          }

          final before = neighbor(i - 1);
          final after = neighbor(i + 1);
          return MoveGuide(position, (point) => Path()..addPolygon([?before, point, ?after], false));
        }
      }
      if (mark is! IntervalMark) continue;
      final leaf = plot.elementStore.markElements().where((e) => e.datum.rowData.index == index).firstOrNull;
      if (leaf == null) continue;
      final attr = leaf.attr;
      if (attr is NormalizedRectAttr) {
        final rect = InteractionUtil.localRectToGlobal(plot, leaf.boundary.asRect);
        final origin = position(null, null);
        final horizontal = coord.visualAxisOf(axis).isX;
        final base = horizontal
            ? (origin.dx > rect.center.dx ? rect.left : rect.right)
            : (origin.dy > rect.center.dy ? rect.top : rect.bottom);
        return MoveGuide(
          position,
          (point) => Path()
            ..addRect(
              horizontal
                  ? Rect.fromPoints(Offset(base, rect.top), Offset(point.dx, rect.bottom))
                  : Rect.fromPoints(Offset(rect.left, base), Offset(rect.right, point.dy)),
            ),
        );
      }
      if (attr is NormalizedArcAttr && coord is ThetaCoordView && y0 != null) {
        final edge = attr.endAngle;
        final fixed = coord.angleAt(attr.startAngle).radians;
        final center = global(coord.coordCenter);
        final inner = coord.radius.atT(attr.innerRadius);
        final outer = coord.radius.atT(attr.outerRadius);
        Offset polarPosition(Normalized? x, Normalized? y) {
          return pieOuterEdgeGlobal(coord, view, attr, Normalized(edge.value + ((y ?? y0).value - y0.value)));
        }

        return MoveGuide(polarPosition, (point) {
          final delta = point - center;
          final scale = coord.contentScale;
          final angle = Offset(delta.dx / scale.dx, delta.dy / scale.dy).direction;
          final positive = coord.coord.sweepAngle.radians > 0;
          final sweep = positive ? (angle - fixed) % (2 * math.pi) : -((fixed - angle) % (2 * math.pi));
          Rect circle(double r) => Rect.fromCenter(center: center, width: 2 * r * scale.dx, height: 2 * r * scale.dy);
          final path = Path()..arcTo(circle(outer), fixed, sweep, true);
          if (inner > 0) {
            path.arcTo(circle(inner), fixed + sweep, -sweep, false);
          } else {
            path.lineTo(center.dx, center.dy);
          }
          return path..close();
        });
      }
    }
    final origin = position(null, null);
    return MoveGuide(position, (point) => Path()..addPolygon([origin, point], false));
  }
}
