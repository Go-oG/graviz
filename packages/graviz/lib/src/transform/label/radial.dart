import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

/// 饼图径向标签布局
///
/// 从扇区外弧沿径向向外延伸形成拐点，再沿水平方向延伸后放置标签，
/// 整体轮廓贴合饼图圆周。支持同扇区多标签纵向堆叠、同侧防重叠避让、
/// 视口钳位与溢出隐藏。
///
/// 通过 [DataLabel.transform] 启用，通过 [DataLabel.labelLine] 设置引导线样式，
/// 可配合 [DataLabel.ignoreViewportClip] 绘制超出饼图外接矩形的标签。
class RadialLabels extends LabelTransform {
  /// 引导线从起点沿半径向外延伸的长度
  final double radialLength;

  /// 拐点之后的水平引导线段长度；为 `0` 时仅保留单段斜向引导线
  final double horizontalLength;

  /// 引导线末端与标签文本之间的水平间距
  final double labelGap;

  /// 引导线起点相对扇区外弧半径的径向偏移
  ///
  /// 为 `0` 时起点位于扇区外弧边缘，正值向外留出空隙，负值向扇区内部缩入
  final double anchorOffset;

  /// 标签之间的最小纵向间距
  ///
  /// 同时用于同扇区多标签的堆叠间距与同侧防重叠避让时的最小间隔
  final double minSpacing;

  /// 是否在同侧对重叠标签进行纵向避让
  final bool avoidOverlap;

  /// 是否将标签纵向位置约束在坐标系视口范围内
  final bool clampToViewport;

  /// 启用 [clampToViewport] 或 [hideOverflow] 时，与视口边界保留的最小内边距
  final double viewportPadding;

  /// 视口空间不足以容纳全部标签（或标签横向超出视口边界）时，
  /// 是否按扇区张角从小到大隐藏溢出标签
  final bool hideOverflow;

  /// 显示标签所需的最小扇区张角；小于该角度的扇区会隐藏标签及引导线
  final Angle minSweepAngle;

  const RadialLabels({
    this.radialLength = 14,
    this.horizontalLength = 8,
    this.labelGap = 4,
    this.anchorOffset = 0,
    this.minSpacing = 4,
    this.avoidOverlap = true,
    this.clampToViewport = true,
    this.viewportPadding = 0,
    this.hideOverflow = false,
    this.minSweepAngle = Angle.zero,
  }) : assert(radialLength >= 0 && radialLength < double.infinity),
       assert(horizontalLength >= 0 && horizontalLength < double.infinity),
       assert(labelGap >= 0 && labelGap < double.infinity),
       assert(anchorOffset > -double.infinity && anchorOffset < double.infinity),
       assert(minSpacing >= 0 && minSpacing < double.infinity),
       assert(viewportPadding >= 0 && viewportPadding < double.infinity);

  @override
  List<Object?> get props => [
    radialLength,
    horizontalLength,
    labelGap,
    anchorOffset,
    minSpacing,
    avoidOverlap,
    clampToViewport,
    viewportPadding,
    hideOverflow,
    minSweepAngle,
  ];

  @override
  void transform(MarkView view, Iterable<MarkElement> elements, Boundary viewport) {
    final minSweep = minSweepAngle.radians.isFinite && minSweepAngle.radians > 0 ? minSweepAngle.radians : 0.0;
    final pies = <Offset, List<_RadialSector>>{};
    var index = 0;

    for (final element in elements) {
      final sector = element.boundary;
      if (sector is! PolarBoundary || element.labels.isEmpty) continue;

      final sweep = (sector.endAngle.radians - sector.startAngle.radians).abs();
      final valid =
          sector.center.isFinite &&
          sector.or.isFinite &&
          sector.or > sector.ir &&
          sector.ir >= 0 &&
          sweep.isFinite &&
          sweep > 0 &&
          sweep + kAccuracy >= minSweep;

      final labels = <({Text2 label, Size size})>[];
      var width = 0.0;
      var height = 0.0;
      for (final label in element.labels) {
        label
          ..show = true
          ..updateLabelLine();
        final size = valid ? label.labelBounds.size : Size.zero;
        label.show = false;
        if (!size.isFinite || size.width < 0 || size.height <= 0) {
          continue;
        }
        if (labels.isNotEmpty) {
          height += minSpacing;
        }
        width = math.max(width, size.width);
        height += size.height;
        labels.add((label: label, size: size));
      }

      if (labels.isEmpty) continue;

      final angle = (sector.startAngle + sector.endAngle) / 2;
      final side = angle.cos < -kAccuracy ? -1.0 : 1.0;
      final startRadius = math.max(0.0, sector.or + anchorOffset);
      final elbowRadius = startRadius + radialLength;
      final start = CoordUtil.circlePoint(startRadius, angle, center: sector.center);
      final elbow = CoordUtil.circlePoint(elbowRadius, angle, center: sector.center);

      pies
          .putIfAbsent(sector.center, () => [])
          .add(
            _RadialSector(
              index: index++,
              center: sector.center,
              sweep: sweep,
              side: side,
              elbowRadius: elbowRadius,
              start: start,
              elbow: elbow,
              size: Size(width, height),
              labels: labels,
            ),
          );
    }

    if (pies.isEmpty) return;

    final bounds = _resolveBounds(view, viewport);
    for (final sectors in pies.values) {
      final left = <_RadialSector>[];
      final right = <_RadialSector>[];
      for (final sector in sectors) {
        (sector.side > 0 ? right : left).add(sector);
      }
      _layoutSide(left, bounds);
      _layoutSide(right, bounds);
    }
  }

  Rect? _resolveBounds(MarkView view, Boundary viewport) {
    final coord = view.coord;
    // 极坐标的 paintBoundary 只包围圆盘，将整个坐标区换算到扇区使用的内容坐标
    final raw = coord is BasicPolarView
        ? coord.selfBox.shift(coord.coordLocalToViewLocal(Offset.zero))
        : viewport.asRect;
    if (!raw.isFinite || raw.isEmpty) return null;
    return viewportPadding > 0 ? raw.deflate(viewportPadding) : raw;
  }

  void _layoutSide(List<_RadialSector> items, Rect? bounds) {
    if (items.isEmpty) return;

    items.sort((a, b) {
      final result = a.elbow.dy.compareTo(b.elbow.dy);
      return result != 0 ? result : a.index.compareTo(b.index);
    });

    if (hideOverflow && bounds != null) {
      if (bounds.isEmpty) return;

      if (!avoidOverlap) {
        for (final item in items) {
          final halfHeight = item.size.height / 2;
          if (item.size.height > bounds.height + kAccuracy) continue;
          final y = clampToViewport
              ? item.elbow.dy.clamp(bounds.top + halfHeight, bounds.bottom - halfHeight).toDouble()
              : item.elbow.dy;
          if (y - halfHeight < bounds.top - kAccuracy || y + halfHeight > bounds.bottom + kAccuracy) continue;
          final bend = _bendAt(item, y);
          if (_fitsHorizontally(item, bend, bounds)) {
            _applyItem(item, y, bend: bend);
          }
        }
        return;
      }

      final active = items
          .where((item) => item.size.height <= bounds.height + kAccuracy && _fitsHorizontally(item, item.elbow, bounds))
          .toList();

      while (active.isNotEmpty) {
        final positions = _solveVertical(active, minY: bounds.top, maxY: bounds.bottom);
        if (positions == null) {
          _removeLowestPriority(active);
          continue;
        }

        final bends = <Offset>[];
        var overflowIndex = -1;
        for (var i = 0; i < active.length; i++) {
          final item = active[i];
          final bend = _bendAt(item, positions[i]);
          bends.add(bend);
          if (!_fitsHorizontally(item, bend, bounds)) {
            if (overflowIndex == -1 || _hasLowerPriority(item, active[overflowIndex])) {
              overflowIndex = i;
            }
          }
        }

        if (overflowIndex == -1) {
          for (var i = 0; i < active.length; i++) {
            _applyItem(active[i], positions[i], bend: bends[i]);
          }
          return;
        }

        active.removeAt(overflowIndex);
      }
      return;
    }

    final hasVerticalBounds = clampToViewport && bounds != null && !bounds.isEmpty;
    if (!avoidOverlap) {
      for (final item in items) {
        var y = item.elbow.dy;
        if (hasVerticalBounds) {
          final halfHeight = item.size.height / 2;
          final minCenter = bounds.top + halfHeight;
          final maxCenter = bounds.bottom - halfHeight;
          y = minCenter <= maxCenter ? y.clamp(minCenter, maxCenter).toDouble() : bounds.center.dy;
        }
        _applyItem(item, y);
      }
      return;
    }

    final positions = hasVerticalBounds
        ? (_solveVertical(items, minY: bounds.top, maxY: bounds.bottom) ?? _solveVertical(items))
        : _solveVertical(items);
    if (positions == null) return;

    for (var i = 0; i < items.length; i++) {
      _applyItem(items[i], positions[i]);
    }
  }

  List<double>? _solveVertical(List<_RadialSector> items, {double? minY, double? maxY}) {
    final count = items.length;
    final offsets = List<double>.filled(count, 0);
    final points = <PavaPoint>[];

    for (var i = 0; i < count; i++) {
      final item = items[i];
      if (i > 0) {
        offsets[i] = offsets[i - 1] + (items[i - 1].size.height + item.size.height) / 2 + minSpacing;
      }

      final offset = offsets[i];
      final target = item.elbow.dy - offset;
      double? lower;
      double? upper;
      if (minY != null && maxY != null) {
        final halfHeight = item.size.height / 2;
        lower = minY + halfHeight - offset;
        upper = maxY - halfHeight - offset;
        if (lower > upper || !lower.isFinite || !upper.isFinite) {
          return null;
        }
      }
      if (!target.isFinite) {
        return null;
      }

      points.add(PavaPoint(target: target, weight: 1, lowerBound: lower, upperBound: upper));
    }

    final fitted = const PavaSolver().trySolve(points);
    if (fitted == null) return null;

    return [for (var i = 0; i < count; i++) fitted[i] + offsets[i]];
  }

  Offset _bendAt(_RadialSector item, double y) {
    final dy = y - item.center.dy;
    final elbowOffsetX = (item.elbow.dx - item.center.dx).abs();
    final circleX = dy.abs() < item.elbowRadius
        ? math.sqrt(math.max(0.0, item.elbowRadius * item.elbowRadius - dy * dy))
        : 0.0;
    final bendOffsetX = math.max(elbowOffsetX, circleX);
    return Offset(item.center.dx + item.side * bendOffsetX, y);
  }

  bool _fitsHorizontally(_RadialSector item, Offset bend, Rect bounds) {
    final edgeX = bend.dx + item.side * (horizontalLength + labelGap);
    final left = item.side > 0 ? edgeX : edgeX - item.size.width;
    final right = item.side > 0 ? edgeX + item.size.width : edgeX;
    return left >= bounds.left - kAccuracy && right <= bounds.right + kAccuracy;
  }

  bool _hasLowerPriority(_RadialSector candidate, _RadialSector current) {
    return candidate.sweep < current.sweep || (candidate.sweep == current.sweep && candidate.index < current.index);
  }

  void _removeLowestPriority(List<_RadialSector> items) {
    var removeIndex = 0;
    for (var i = 1; i < items.length; i++) {
      if (_hasLowerPriority(items[i], items[removeIndex])) {
        removeIndex = i;
      }
    }
    items.removeAt(removeIndex);
  }

  void _applyItem(_RadialSector item, double y, {Offset? bend}) {
    final resolvedBend = bend ?? _bendAt(item, y);
    final end = resolvedBend.translate(item.side * horizontalLength, 0);
    final labelEdgeX = end.dx + item.side * labelGap;

    var top = y - item.size.height / 2;
    for (final (label: label, size: size) in item.labels) {
      final x = item.side > 0 ? labelEdgeX + size.width / 2 : labelEdgeX - size.width / 2;
      label
        ..show = true
        ..update(position: Offset(x, top + size.height / 2), align: Alignment.center);
      top += size.height + minSpacing;
    }

    for (final entry in item.labels) {
      final label = entry.label;
      if (label.labelLine?.canDrawStroke != true) continue;

      final points = <Offset>[item.start];
      final pushedOut = (resolvedBend.dx - item.elbow.dx).abs() > kAccuracy;
      if (pushedOut && (item.elbow - points.last).distanceSquared > kAccuracy * kAccuracy) {
        points.add(item.elbow);
      }
      if ((resolvedBend - points.last).distanceSquared > kAccuracy * kAccuracy) {
        points.add(resolvedBend);
      }
      if (horizontalLength > 0) {
        points.add(end);
      }
      if (points.length >= 2) {
        final path = Path()..moveTo(points.first.dx, points.first.dy);
        for (var i = 1; i < points.length; i++) {
          path.lineTo(points[i].dx, points[i].dy);
        }
        label.updateLabelLine(path: path);
      }
      break;
    }
  }
}

final class _RadialSector {
  final int index;
  final Offset center;
  final double sweep;
  final double side;
  final double elbowRadius;
  final Offset start;
  final Offset elbow;
  final Size size;
  final List<({Text2 label, Size size})> labels;

  const _RadialSector({
    required this.index,
    required this.center,
    required this.sweep,
    required this.side,
    required this.elbowRadius,
    required this.start,
    required this.elbow,
    required this.size,
    required this.labels,
  });
}
