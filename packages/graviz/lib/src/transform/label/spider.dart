import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_op/graviz_op.dart' show PavaPoint, PavaSolver;

/// 饼图外侧标签的引导线布局方式
enum SpiderLabelMode {
  /// 同侧标签和引导线拐点分别对齐到固定列
  fixedColumn,

  /// 默认值，由避让后的 Y 坐标计算引导线在椭圆上的拐点
  ellipse,

  /// 保留从扇区边缘出发的径向线段，再过渡到固定列
  radialExtension,

  /// 从扇区边缘径向伸出，再水平走到固定列附近，密集标签优先朝圆心水平线避让
  routedColumn,
}

/// 饼图外侧标签布局。标签保留扇区的纵向顺序，并在视口内避让
///
/// 通过 [DataLabel.transform] 启用。同一扇区的多个标签纵向排列，共用一条引导线
/// 通过 [DataLabel.labelLine] 设置线条样式，通过 [DataLabel.ignoreViewportClip]
/// 绘制完全位于饼图视口外的标签
class SpiderLabelLayout extends LabelTransform {
  final SpiderLabelMode mode;

  /// 标签之间的最小纵向间距
  final double minSpacing;

  /// 标签理想位置距扇区外弧的径向距离
  /// 在 [SpiderLabelMode.radialExtension] 和 [SpiderLabelMode.routedColumn] 下也是首段的实际长度
  final double radialLength;

  /// 在最大径向延伸半径外预留的间距
  final double railPadding;

  /// 引导线拐点在预留间距之外最多再向外延伸的距离，单位为逻辑像素
  /// 当视口较窄时缩短这段距离，给文字和水平线段留出空间
  /// 在 [SpiderLabelMode.routedColumn] 下，此宽度用于标签列前的过渡段
  final double maxRoutingWidth;

  /// 引导线末端的水平延伸长度
  final double horizontalLength;

  /// 引导线终点与标签之间的间距
  final double labelGap;

  /// 由水平布线距离换算标签的最大纵向避让量，单位为度
  /// 在 [SpiderLabelMode.radialExtension] 和 [SpiderLabelMode.routedColumn] 下也是过渡段与末端水平线的最大夹角
  final double maxTurnAngle;

  /// 椭圆模式下分配给纵向避让的布线宽度比例，其余宽度留给椭圆曲率
  final double routeFraction;

  const SpiderLabelLayout({
    this.mode = SpiderLabelMode.ellipse,
    this.minSpacing = 4,
    this.radialLength = 6,
    this.railPadding = 1,
    this.maxRoutingWidth = 32,
    this.horizontalLength = 6,
    this.labelGap = 4,
    this.maxTurnAngle = 45,
    this.routeFraction = 0.65,
  }) : assert(minSpacing >= 0),
       assert(radialLength > 0),
       assert(railPadding > 0),
       assert(maxRoutingWidth >= 0 && maxRoutingWidth < double.infinity),
       assert(horizontalLength > 0),
       assert(labelGap >= 0),
       assert(maxTurnAngle > 0 && maxTurnAngle < 90),
       assert(routeFraction > 0 && routeFraction < 1);

  @override
  List<Object?> get props => [
    mode,
    minSpacing,
    radialLength,
    railPadding,
    maxRoutingWidth,
    horizontalLength,
    labelGap,
    maxTurnAngle,
    routeFraction,
  ];

  bool get _hasRadialSegment => mode == SpiderLabelMode.radialExtension || mode == SpiderLabelMode.routedColumn;

  @override
  void transform(MarkView view, Iterable<MarkElement> elements, Boundary viewport) {
    final pies = <Offset, List<_SpiderSector>>{};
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
          sweep > 0;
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

      if (labels.isNotEmpty) {
        pies
            .putIfAbsent(sector.center, () => [])
            .add(
              _SpiderSector(boundary: sector, sweep: sweep, size: Size(width, height), labels: labels),
            );
      }
    }
    if (pies.isEmpty) {
      return;
    }

    final coord = view.coord;
    // 极坐标的 paintBoundary 只包围圆盘
    // 将整个坐标区换算到扇区使用的内容坐标
    final bounds = coord is BasicPolarView
        ? coord.selfBox.shift(coord.coordLocalToViewLocal(Offset.zero))
        : viewport.asRect;
    if (!bounds.isFinite || bounds.isEmpty) {
      return;
    }

    for (final MapEntry(key: center, value: sectors) in pies.entries) {
      final radius = sectors.fold(0.0, (radius, sector) => math.max(radius, sector.boundary.or));
      final radialRadius = radius + radialLength;
      final labels = <SpiderLabel>[
        for (var i = 0; i < sectors.length; i++)
          _labelAt(
            index: i,
            value: sectors[i].sweep,
            angle: (sectors[i].boundary.startAngle.radians + sectors[i].boundary.endAngle.radians) / 2,
            size: sectors[i].size,
            center: center,
            radius: sectors[i].boundary.or,
          ),
      ];

      _layoutLabels(labels, bounds, center, radialRadius);
      for (final label in labels) {
        final rect = label.rect;
        if (rect != null) {
          _applyLayout(sectors[label.index], label, rect);
        }
      }
    }
  }

  void _applyLayout(_SpiderSector sector, SpiderLabel result, Rect rect) {
    var top = rect.top;
    for (final (label: label, size: size) in sector.labels) {
      final x = result.isRight ? rect.left + size.width / 2 : rect.right - size.width / 2;
      label
        ..show = true
        ..update(position: Offset(x, top + size.height / 2), align: Alignment.center);
      top += size.height + minSpacing;
    }

    for (final entry in sector.labels) {
      final label = entry.label;
      if (label.labelLine?.canDrawStroke != true) continue;

      final points = result.linePoints;
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (var i = 1; i < points.length; i++) {
        path.lineTo(points[i].dx, points[i].dy);
      }
      label.updateLabelLine(path: path);
      break;
    }
  }

  SpiderLabel _labelAt({
    required int index,
    required double value,
    double weight = 1,
    required double angle,
    required Size size,
    required Offset center,
    required double radius,
  }) {
    final direction = Offset(math.cos(angle), math.sin(angle));
    return SpiderLabel(
      index: index,
      value: value,
      weight: weight,
      angle: angle,
      size: size,
      isRight: direction.dx >= 0,
      anchor: center + direction * radius,
      radialPoint: center + direction * (radius + radialLength),
    );
  }

  void _layoutLabels(List<SpiderLabel> labels, Rect bounds, Offset center, double radialRadius) {
    final left = <SpiderLabel>[];
    final right = <SpiderLabel>[];
    for (final label in labels) {
      (label.isRight ? right : left).add(label);
    }
    _layoutSide(labels: left, bounds: bounds, center: center, radialRadius: radialRadius, isRight: false);
    _layoutSide(labels: right, bounds: bounds, center: center, radialRadius: radialRadius, isRight: true);
  }

  /// 对饼图单侧标签进行布局
  void _layoutSide({
    required List<SpiderLabel> labels,
    required Rect bounds,
    required Offset center,
    required double radialRadius,
    required bool isRight,
  }) {
    if (labels.isEmpty) return;

    final sign = isRight ? 1.0 : -1.0;

    final sideWidth = isRight ? bounds.right - center.dx : center.dx - bounds.left;

    final railStart = radialRadius + railPadding;
    final maxLabelWidth = sideWidth - railStart - horizontalLength - labelGap;
    final radial = _hasRadialSegment;
    final active = labels.where((label) {
      final start = radial ? label.radialPoint : label.anchor;
      return label.size.width <= maxLabelWidth &&
          label.size.height <= bounds.height &&
          start.dy >= bounds.top &&
          start.dy <= bounds.bottom;
    }).toList();

    // 保持扇区锚点的纵向相对顺序
    active.sort((a, b) {
      final result = radial ? a.idealY.compareTo(b.idealY) : a.anchor.dy.compareTo(b.anchor.dy);
      return result != 0 ? result : a.index.compareTo(b.index);
    });

    // 如果空间不足，隐藏低优先级标签后重新求解
    while (active.isNotEmpty) {
      final success = _solveSide(
        labels: active,
        bounds: bounds,
        center: center,
        sign: sign,
        radialRadius: radialRadius,
        railStart: railStart,
        sideWidth: sideWidth,
      );

      if (success) {
        return;
      }

      // 优先移除扇区数值最小的标签
      var removeIndex = 0;

      for (var i = 1; i < active.length; i++) {
        final current = active[i];
        final selected = active[removeIndex];

        if (current.value < selected.value || (current.value == selected.value && current.index < selected.index)) {
          removeIndex = i;
        }
      }

      active.removeAt(removeIndex);
    }
  }

  /// 求解单侧标签的完整约束布局
  /// 返回 false 表示当前标签集合不存在可行解
  bool _solveSide({
    required List<SpiderLabel> labels,
    required Rect bounds,
    required Offset center,
    required double sign,
    required double radialRadius,
    required double railStart,
    required double sideWidth,
  }) {
    final count = labels.length;

    var maxWidth = 0.0;
    for (final label in labels) {
      maxWidth = math.max(maxWidth, label.size.width);
    }

    final ellipse = mode == SpiderLabelMode.ellipse;
    final routedColumn = mode == SpiderLabelMode.routedColumn;

    final availableWidth = sideWidth - maxWidth - horizontalLength - labelGap - railStart;
    final routeWidth = math.min(maxRoutingWidth, math.max(0.0, availableWidth));
    final bendRadius = railStart + routeWidth;

    final radial = _hasRadialSegment;
    final railX = center.dx + sign * railStart;
    // 椭圆需要给拐点留出余量，所以先用比椭圆水平半径更小的距离约束纵向位移。
    final routeEnd = ellipse ? radialRadius + routeWidth * routeFraction : bendRadius;
    final slope = math.tan(maxTurnAngle * math.pi / 180);

    // 扣除累计间距后，等值的拟合点就是 routedColumn 可整体平移的一组标签。
    final offsets = List<double>.filled(count, 0);
    final points = <PavaPoint>[];

    for (var i = 0; i < count; i++) {
      final label = labels[i];
      final halfHeight = label.size.height / 2;

      if (i > 0) {
        final previous = labels[i - 1];
        offsets[i] = offsets[i - 1] + (previous.size.height + label.size.height) / 2 + minSpacing;
      }

      final start = radial ? label.radialPoint : label.anchor;
      final relative = start - center;
      final dx = routeEnd - relative.dx.abs();
      final maxDeltaY = (routedColumn ? routeWidth : dx) * slope;
      var minY = math.max(bounds.top + halfHeight, label.idealY - maxDeltaY);
      var maxY = math.min(bounds.bottom - halfHeight, label.idealY + maxDeltaY);

      // 直接从圆弧或径向延伸点出发的过渡段需留在切线外侧。
      // routedColumn 的过渡段已经从饼图外侧的固定 X 坐标开始。
      if (!routedColumn && relative.dy != 0) {
        final tangentY = start.dy - dx * relative.dx.abs() / relative.dy;
        if (relative.dy > 0) {
          minY = math.max(minY, tangentY);
        } else {
          maxY = math.min(maxY, tangentY);
        }
      }

      final offset = offsets[i];
      final target = label.idealY - offset;
      final lower = minY - offset;
      final upper = maxY - offset;
      if (minY > maxY || !target.isFinite || !lower.isFinite || !upper.isFinite) {
        return false;
      }

      points.add(PavaPoint(target: target, weight: label.weight, lowerBound: lower, upperBound: upper));
    }

    final fitted = const PavaSolver().trySolve(points);

    if (fitted == null) {
      return false;
    }

    if (routedColumn) {
      _alignColumnTransitions(labels, fitted, points, center.dy);
    }

    final positions = [for (var i = 0; i < count; i++) fitted[i] + offsets[i]];
    final ellipseB = ellipse
        ? _ellipseHeight(labels, positions, center, radialRadius - radialLength, railStart, bendRadius)
        : 0.0;

    for (var i = 0; i < count; i++) {
      final label = labels[i];
      final y = positions[i];
      final t = ellipse ? (y - center.dy) / ellipseB : 0.0;
      final bend = Offset(center.dx + sign * bendRadius * math.sqrt(math.max(0.0, 1 - t * t)), y);
      final end = bend.translate(sign * horizontalLength, 0);
      final labelX = label.isRight ? end.dx + labelGap : end.dx - labelGap - label.size.width;

      label.rect = Rect.fromLTWH(labelX, y - label.size.height / 2, label.size.width, label.size.height);
      label.linePoints = [
        label.anchor,
        if (radial) label.radialPoint,
        if (routedColumn) Offset(railX, label.radialPoint.dy),
        bend,
        end,
      ];
    }
    return true;
  }

  /// 保序回归中共享同一值的标签已按最小间距排成一组。整组在可行范围内移动，
  /// 让顶部的过渡段尽量朝下、底部的过渡段尽量朝上。
  void _alignColumnTransitions(
    List<SpiderLabel> labels,
    List<double> fitted,
    List<PavaPoint> points,
    double centerY,
  ) {
    var first = 0;
    while (first < fitted.length) {
      var last = first;
      while (last + 1 < fitted.length && fitted[last + 1] == fitted[first]) {
        last++;
      }

      final above = labels[last].idealY < centerY;
      final below = labels[first].idealY > centerY;
      if (last > first && (above || below)) {
        num min = first == 0 ? -double.infinity : fitted[first - 1];
        num max = last + 1 == fitted.length ? double.infinity : fitted[last + 1];
        num preferred = fitted[first];
        for (var i = first; i <= last; i++) {
          final point = points[i];
          min = math.max(min, point.lowerBound!);
          max = math.min(max, point.upperBound!);
          // 让水平段先到达文字靠外的一边，再折向文字中心。
          final halfHeight = labels[i].size.height / 2;
          preferred = above
              ? math.max(preferred, point.target + halfHeight)
              : math.min(preferred, point.target - halfHeight);
        }
        fitted.fillRange(first, last + 1, preferred.clamp(min, max).toDouble());
      }
      first = last + 1;
    }
  }

  /// 用最终的标签位置确定椭圆的纵向半径。每条线都从扇区外弧向外出发，
  /// 且整块文字位于饼图之外。
  double _ellipseHeight(
    List<SpiderLabel> labels,
    List<double> positions,
    Offset center,
    double radius,
    double railStart,
    double ellipseA,
  ) {
    var ellipseB = railStart;
    for (var i = 0; i < labels.length; i++) {
      final label = labels[i];
      final y = positions[i] - center.dy;
      if (y == 0) continue;

      final anchor = label.anchor - center;
      final anchorX = anchor.dx.abs();
      final tangentX = anchorX > kAccuracy ? anchorX + anchor.dy * (anchor.dy - y) / anchorX : 0.0;
      final nearestY = math.max(0.0, y.abs() - label.size.height / 2);
      final labelX = math.sqrt(math.max(0.0, radius * radius - nearestY * nearestY)) - horizontalLength - labelGap;
      final ratio = math.max(0.0, math.max(tangentX, labelX)) / ellipseA;
      final minHeight = y.abs() / math.sqrt(math.max(0.0, 1 - ratio * ratio));
      ellipseB = math.max(ellipseB, math.max(y.abs() + railPadding, minHeight));
    }
    return ellipseB;
  }
}

final class _SpiderSector {
  final PolarBoundary boundary;
  final double sweep;
  final Size size;
  final List<({Text2 label, Size size})> labels;

  const _SpiderSector({required this.boundary, required this.sweep, required this.size, required this.labels});
}

/// 单个饼图标签的布局结果
class SpiderLabel {
  final int index;
  final double value;
  final double weight;
  final double angle;
  final Size size;
  final bool isRight;

  /// 饼图边缘锚点
  final Offset anchor;

  /// 径向延伸点
  final Offset radialPoint;

  /// 标签理想中心 Y 坐标
  double get idealY => radialPoint.dy;

  /// 标签最终绘制区域，为 null 表示隐藏
  Rect? rect;

  /// 完整的引导线坐标
  List<Offset> linePoints = const [];

  bool get visible => rect != null;

  Offset? get position => rect?.topLeft;

  double? get y => rect?.center.dy;

  SpiderLabel({
    required this.index,
    required this.value,
    required this.weight,
    required this.angle,
    required this.size,
    required this.isRight,
    required this.anchor,
    required this.radialPoint,
  });
}
