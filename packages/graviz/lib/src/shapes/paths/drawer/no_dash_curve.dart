import 'package:graviz/graviz.dart';

/// 无虚线曲线路径绘制器
final class NoDashCurveDrawer extends PathsDrawer {
  NoDashCurveDrawer(super.meta);

  @override
  void drawVisibleLength(Canvas2 canvas, PaintStyle style, double drawLen) {
    drawNoDashVisibleLength(canvas, style, drawLen);
  }

  @override
  void drawRanges(Canvas2 canvas, PaintStyle style, List<DoubleRange> ranges) {
    if (ranges.isEmpty || !style.canDrawStroke) {
      return;
    }
    final path = meta.pathForRanges(ranges);
    if (path != null) {
      canvas.drawPath(path, getStrokePaint(style));
    }
  }
}
