import 'package:graviz/graviz.dart';

/// 无虚线直线路径绘制器
final class NoDashLineDrawer extends PathsDrawer {
  NoDashLineDrawer(super.meta);

  @override
  void drawVisibleLength(Canvas2 canvas, PaintStyle style, double drawLen) {
    // 使用路径绘制，保证折线拐点处的连接效果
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
