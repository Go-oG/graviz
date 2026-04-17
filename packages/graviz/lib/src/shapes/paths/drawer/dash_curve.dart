import 'dart:ui';

import 'package:graviz/graviz.dart';

/// 虚线曲线路径绘制器
final class DashCurveDrawer extends PathsDrawer {
  DashCurveDrawer(super.meta);

  @override
  void drawVisibleLength(Canvas2 canvas, PaintStyle style, double drawLen) {
    if (!meta.owner.curveDashByPath) {
      final points = meta.linePointsForDashPrefix(drawLen);
      if (points != null) {
        canvas.drawRawPoints(PointMode.lines, points, getStrokePaint(style));
      }
      return;
    }
    meta.drawDashPrefix(canvas, getStrokePaint(style), drawLen);
  }

  @override
  void drawRanges(Canvas2 canvas, PaintStyle style, List<DoubleRange> ranges) {
    if (ranges.isEmpty || !style.canDrawStroke) {
      return;
    }
    if (!meta.owner.curveDashByPath) {
      final points = meta.linePointsForRanges(ranges);
      if (points != null) {
        canvas.drawRawPoints(PointMode.lines, points, getStrokePaint(style));
      }
      return;
    }
    final path = meta.pathForRanges(ranges);
    if (path != null) {
      canvas.drawPath(path, getStrokePaint(style));
    }
  }
}
