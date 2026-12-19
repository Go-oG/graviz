import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

/// 提示框几何与位置计算工具集，提供焦点轴投影、角距离、叶图元中心及组合图元最近点解析
abstract final class TooltipUtil {
  static bool isCircularCoord(CoordView coord) => coord.coordType.isPolar || coord.coordType.isHelix;

  /// 清洗并裁剪提示框的最小/最大宽度约束。
  static ({double minWidth, double maxWidth}) sanitizeWidthBounds(
    Tooltip tooltip, {
    double? availableWidth,
    double horizontalInset = 0,
  }) {
    final fallbackMax = availableWidth == null
        ? double.infinity
        : math.max(0.0, availableWidth - horizontalInset);
    final rawMax = tooltip.maxWidth.isFinite && tooltip.maxWidth > 0
        ? math.max(0.0, tooltip.maxWidth - (availableWidth == null ? horizontalInset : 0.0))
        : fallbackMax;
    final maxWidth = math.min(rawMax, fallbackMax);
    final rawMin = tooltip.minWidth.isFinite && tooltip.minWidth > 0
        ? math.max(0.0, tooltip.minWidth - (availableWidth == null ? horizontalInset : 0.0))
        : 0.0;
    return (minWidth: math.min(rawMin, maxWidth), maxWidth: maxWidth);
  }

  static double axisDistance(double a, double b, {required bool isCircular}) {
    final diff = (a - b).abs();
    if (!isCircular) {
      return diff;
    }
    final wrapped = (math.pi * 2 - diff).abs();
    return wrapped < diff ? wrapped : diff;
  }

  static double focusAxisValueOf(CoordView coord, Offset globalPosition) {
    final local = coord.globalToLocal(globalPosition, includeScroll: false);
    if (isCircularCoord(coord)) {
      final center = coord.windowBox.center;
      return math.atan2(local.dy - center.dy, local.dx - center.dx);
    }
    return coord.visualAxisOf(AxisDim.x).isX ? local.dx : local.dy;
  }

  /// 单点悬停命中组合图元（折线/面积/路径）时，查找最接近指针的叶节点，与 AntV G2 `seriesItems` 行为对齐
  static ({LeafElement leaf, Offset centerGlobal})? resolveNearestLeafInGroup(
    CoordView coord,
    MarkView view,
    ElementGroup group,
    Offset globalPosition, {
    bool Function(LeafElement)? visible,
  }) {
    final leaves = group.elementList;
    if (leaves.isEmpty) {
      return null;
    }
    final xScale = view.scaleOf(view.mark, Dim.x);
    final yScale = view.scaleOf(view.mark, Dim.y);
    final markType = view.mark.markType;
    final matchByAxis = markType == MarkType.line || markType == MarkType.area;
    final isCircular = isCircularCoord(coord);
    final pointerFocus = matchByAxis ? focusAxisValueOf(coord, globalPosition) : double.nan;

    LeafElement? bestLeaf;
    Offset? bestCenter;
    var bestAxisDist = double.infinity;
    var bestDistSq = double.infinity;

    for (final leaf in leaves) {
      if (leaf.removed || (visible != null && !visible(leaf))) {
        continue;
      }
      final center = InteractionUtil.leafCenterGlobal(view, leaf, xScale: xScale, yScale: yScale);
      if (center == null) {
        continue;
      }
      final dx = center.dx - globalPosition.dx;
      final dy = center.dy - globalPosition.dy;
      final distSq = dx * dx + dy * dy;

      if (matchByAxis && pointerFocus.isFinite) {
        final leafFocus = focusAxisValueOf(coord, center);
        if (!leafFocus.isFinite) {
          continue;
        }
        final axisDist = axisDistance(leafFocus, pointerFocus, isCircular: isCircular);
        if (axisDist < bestAxisDist || (axisDist == bestAxisDist && distSq < bestDistSq)) {
          bestLeaf = leaf;
          bestCenter = center;
          bestAxisDist = axisDist;
          bestDistSq = distSq;
        }
      } else if (distSq < bestDistSq) {
        bestLeaf = leaf;
        bestCenter = center;
        bestDistSq = distSq;
      }
    }

    if (bestLeaf != null && bestCenter != null) {
      return (leaf: bestLeaf, centerGlobal: bestCenter);
    }
    for (final leaf in leaves) {
      if (!leaf.removed && (visible == null || visible(leaf))) {
        return (leaf: leaf, centerGlobal: globalPosition);
      }
    }
    return null;
  }
}
