import 'dart:ui';

import 'package:graviz/graviz.dart';

/// 根据路径长度百分比计算线宽（像素，完整宽度）
typedef PathWidthByPercent = double Function(double percent);

/// 路径绘制器的基础抽象
abstract class PathsDrawer implements Disposable {
  final PathsMeta meta;

  PathsDrawer(this.meta);

  Paint getStrokePaint(PaintStyle style) => meta.owner.getStrokePaint(style, strokeWidth: meta.owner.strokeWidth);

  /// 按虚线方式绘制当前可见范围
  ///
  /// 无虚线绘制器会覆盖该方法，以复用完整的路径快速绘制。
  void draw(Canvas2 canvas, Boundary? viewport, PaintStyle style, double animateT) {
    final drawLen = _drawLengthIfVisible(viewport, style, animateT);
    if (drawLen <= 0) {
      return;
    }
    drawVisibleLength(canvas, style, drawLen);
  }

  /// 按已校验可见长度绘制（默认走增量虚线绘制）
  void drawVisibleLength(Canvas2 canvas, PaintStyle style, double drawLen) {
    meta.drawDashPrefix(canvas, getStrokePaint(style), drawLen);
  }

  void drawRanges(Canvas2 canvas, PaintStyle style, List<DoubleRange> ranges);

  /// 根据动画进度计算当前可见路径长度
  double visibleLength(double animateT) {
    final drawT = animateT.clamp(0.0, 1.0);
    if (drawT <= 0 || meta.totalLength <= 0) {
      return 0;
    }
    return meta.totalLength * drawT;
  }

  bool canDraw(Boundary? viewport, PaintStyle style, double animateT) =>
      _drawLengthIfVisible(viewport, style, animateT) > 0;

  double _drawLengthIfVisible(Boundary? viewport, PaintStyle style, double animateT) {
    if (!style.canDrawStroke) {
      return 0;
    }
    final drawLen = visibleLength(animateT);
    if (drawLen <= 0) {
      return 0;
    }
    if (viewport != null && !viewport.asRect.isInfinite && !meta.bounds.overlaps(viewport.asRect)) {
      return 0;
    }
    return drawLen;
  }

  /// 无虚线路径共用的快速绘制（完整路径直出 + 单调动画增量前缀）
  void drawNoDashVisibleLength(Canvas2 canvas, PaintStyle style, double drawLen) {
    if (drawLen >= meta.totalLength - kAccuracy) {
      canvas.drawPath(meta.fullPath, getStrokePaint(style));
      return;
    }
    final path = meta.prefixPath(drawLen);
    if (path != null) {
      canvas.drawPath(path, getStrokePaint(style));
    }
  }

  @override
  void dispose() {}
}
