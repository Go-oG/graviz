import 'package:graviz/graviz.dart';

/// 虚线直线路径绘制器
final class DashLineDrawer extends PathsDrawer {
  DashLineDrawer(super.meta);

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
