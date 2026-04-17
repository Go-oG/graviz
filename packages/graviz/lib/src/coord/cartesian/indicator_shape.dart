import 'dart:ui';

import 'package:graviz/graviz.dart';

class CartesianAxisIndicatorShape extends BaseIndicatorShape {
  Rect plotRect;

  /// 是否将 pointer 限制到 plotRect 内
  final bool clampToPlotRect;

  /// 是否仅当 pointer 落在 plotRect 内才显示
  final bool hideWhenPointerOutside;

  IndicatorLabelAlign xLabelAlign;
  IndicatorLabelAlign yLabelAlign;

  CartesianAxisIndicatorShape({
    required this.plotRect,
    this.clampToPlotRect = true,
    this.hideWhenPointerOutside = false,
    this.xLabelAlign = IndicatorLabelAlign.center,
    this.yLabelAlign = IndicatorLabelAlign.auto,
    super.style,
  });

  @override
  IndicatorResolvedValue? resolve(Offset p) {
    final isInside = plotRect.contains(p);
    if (hideWhenPointerOutside && !isInside) {
      return null;
    }

    final point = clampToPlotRect
        ? Offset(p.dx.clamp(plotRect.left, plotRect.right), p.dy.clamp(plotRect.top, plotRect.bottom))
        : p;

    final width = plotRect.width;
    final height = plotRect.height;

    final xRatio = width <= 0 ? 0.0 : ((point.dx - plotRect.left) / width).clamp(0.0, 1.0);

    final yRatio = height <= 0 ? 0.0 : ((point.dy - plotRect.top) / height).clamp(0.0, 1.0);

    return IndicatorResolvedValue(
      point: point,
      xValue: point.dx - plotRect.left,
      yValue: point.dy - plotRect.top,
      xRatio: xRatio,
      yRatio: yRatio,
    );
  }

  @override
  void drawResolved(Canvas2 canvas, IndicatorResolvedValue resolved) {
    final point = resolved.point;

    if (style.showX) {
      _drawXIndicator(canvas, point.dx);
    }

    if (style.showY) {
      _drawYIndicator(canvas, point.dy);
    }

    if (style.showMarker) {
      drawMarker(canvas, point);
    }

    if (style.showXLabel) {
      final text = resolved.xValue.toStringAsFixed(1);
      var p = Offset(point.dx, plotRect.bottom + style.xLabelOffset);
      p = applyDirectionalAlign(anchor: p, direction: const Offset(1, 0), distance: 10, align: xLabelAlign);
      drawXLabel(canvas, text, p);
    }

    if (style.showYLabel) {
      final text = resolved.yValue.toStringAsFixed(1);
      final direction = point.dx >= plotRect.center.dx ? const Offset(-1, 0) : const Offset(1, 0);
      var p = Offset(plotRect.left - style.yLabelOffset, point.dy);
      p = applyDirectionalAlign(anchor: p, direction: direction, distance: 10, align: yLabelAlign);
      drawYLabel(canvas, text, p);
    }
  }

  void _drawXIndicator(Canvas2 canvas, double x) {
    drawLine(canvas, Offset(x, plotRect.top), Offset(x, plotRect.bottom), style.xStyle);
  }

  void _drawYIndicator(Canvas2 canvas, double y) {
    drawLine(canvas, Offset(plotRect.left, y), Offset(plotRect.right, y), style.yStyle);
  }
}
