import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

/// 围绕 [PointMark] 锚点搜索标签位置的贪心布局。
///
/// 候选包含原位置和点图形外侧的八个方向。优先处理可用候选较少的标签，
/// 为每个标签选取最接近原位置的空位。没有可用位置的标签会被隐藏。
class PointLabelLayout extends LabelTransform {
  /// 搜索外侧候选时，标签与所属点图形之间的最小距离。
  final double pointGap;

  /// 标签之间的最小距离。
  final double labelGap;

  /// 相邻搜索圈在横纵方向上的距离增量。
  final double searchStep;

  /// 每个方向尝试的位置数量，包含距离点图形最近的位置。
  final int searchRings;

  const PointLabelLayout({
    this.pointGap = 4,
    this.labelGap = 2,
    this.searchStep = 6,
    this.searchRings = 3,
  }) : assert(pointGap >= 0 && pointGap < double.infinity),
       assert(labelGap >= 0 && labelGap < double.infinity),
       assert(searchStep > 0 && searchStep < double.infinity),
       assert(searchRings > 0);

  @override
  List<Object?> get props => [pointGap, labelGap, searchStep, searchRings];

  static const _directions = [
    Offset(0, -1),
    Offset(1, -1),
    Offset(1, 0),
    Offset(1, 1),
    Offset(0, 1),
    Offset(-1, 1),
    Offset(-1, 0),
    Offset(-1, -1),
  ];

  @override
  void transform(MarkView view, Iterable<MarkElement> elements, Boundary viewport) {
    final bounds = viewport.asRect;
    if (!bounds.isFinite || bounds.isEmpty) return;

    final points = <_PointMarker>[];
    for (final element in elements) {
      if (element.removed || element.shape is EmptyShape) continue;

      final rect = element.boundary.asRect;
      if (!rect.isFinite || rect.width < 0 || rect.height < 0) continue;
      points.add(_PointMarker(element, rect));
    }
    final obstacles = RTree<_PointMarker>((point) => point.bounds)..addAll(points.where((p) => !p.bounds.isEmpty));

    final labels = <_PointLabel>[];
    for (final point in points) {
      for (final label in point.element.labels) {
        final original = label.labelBounds;
        if (!original.isFinite || original.isEmpty) continue;

        final candidates = <Rect>[
          // 原位置可以位于自身点图形上，例如配置了 LabelPosition.inside。
          if (_fits(original, bounds, obstacles, ownPoint: point)) original,
          for (final candidate in _surrounding(point.bounds, original.size))
            if (candidate != original && _fits(candidate, bounds, obstacles)) candidate,
        ];
        labels.add(_PointLabel(label, point.bounds, original, candidates, labels.length));
      }
    }

    labels.sort((a, b) {
      final room = a.candidates.length.compareTo(b.candidates.length);
      return room != 0 ? room : a.index.compareTo(b.index);
    });

    final placed = RTree<Rect>((rect) => rect);
    for (final entry in labels) {
      final originalCenter = entry.original.center;
      Rect? best;
      var bestDistance = double.infinity;
      for (final candidate in entry.candidates) {
        final distance = (candidate.center - originalCenter).distanceSquared;
        if (distance >= bestDistance) continue;

        final clearance = candidate.inflate(labelGap);
        if (placed.searchSingle(clearance, clearance.overlaps) != null) continue;

        best = candidate;
        bestDistance = distance;
        if (distance == 0) break;
      }

      final label = entry.label;
      if (best == null) {
        label
          ..show = false
          ..updateLabelLine();
        continue;
      }

      placed.add(best);
      if (best == entry.original) continue;

      label.update(position: label.offset + (best.center - originalCenter));
      label.updateLabelLine(path: label.labelLine?.canDrawStroke == true ? _guideLine(entry.point, best) : null);
    }
  }

  bool _fits(Rect rect, Rect bounds, RTree<_PointMarker> obstacles, {_PointMarker? ownPoint}) {
    return rect.isFinite &&
        rect.left >= bounds.left &&
        rect.right <= bounds.right &&
        rect.top >= bounds.top &&
        rect.bottom <= bounds.bottom &&
        obstacles.searchSingle(rect, (point) => !identical(point, ownPoint) && rect.overlaps(point.bounds)) == null;
  }

  Iterable<Rect> _surrounding(Rect point, Size label) sync* {
    final center = point.center;
    for (var ring = 0; ring < searchRings; ring++) {
      final gap = pointGap + ring * searchStep;
      final dx = (point.width + label.width) / 2 + gap;
      final dy = (point.height + label.height) / 2 + gap;
      for (final direction in _directions) {
        yield Rect.fromCenter(
          center: center.translate(direction.dx * dx, direction.dy * dy),
          width: label.width,
          height: label.height,
        );
      }
    }
  }

  Path? _guideLine(Rect point, Rect label) {
    final center = point.center;
    final end = Offset(center.dx.clamp(label.left, label.right), center.dy.clamp(label.top, label.bottom));
    final delta = end - center;
    final tx = delta.dx == 0 ? double.infinity : point.width / 2 / delta.dx.abs();
    final ty = delta.dy == 0 ? double.infinity : point.height / 2 / delta.dy.abs();
    final t = math.min(tx, ty);
    if (t >= 1) return null;

    final start = center + delta * t;
    return Path()
      ..moveTo(start.dx, start.dy)
      ..lineTo(end.dx, end.dy);
  }
}

final class _PointMarker {
  final MarkElement element;
  final Rect bounds;

  const _PointMarker(this.element, this.bounds);
}

final class _PointLabel {
  final Text2 label;
  final Rect point;
  final Rect original;
  final List<Rect> candidates;
  final int index;

  const _PointLabel(this.label, this.point, this.original, this.candidates, this.index);
}
