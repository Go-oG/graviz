import 'dart:ui';

import 'package:graviz/graviz.dart';

enum SliderVisualState { normal, hovered, active, disabled }

enum SliderActionPhase { initial, start, update, end }

enum SliderTrackBehavior { none, center }

/// 控件读取的坐标状态快照
class SliderState {
  final NormalizedRange range;
  final double scroll;
  final double contentLength;
  final bool scrollEnabled;
  final bool zoomEnabled;

  const SliderState({
    required this.range,
    required this.scroll,
    required this.contentLength,
    required this.scrollEnabled,
    required this.zoomEnabled,
  });
}

/// 为笛卡尔控件提供状态和视口
abstract interface class SliderDataSource {
  Coord get controlCoord;

  SliderState sliderStateOf(AxisDim direction);
}

void drawSliderRRect(Canvas2 canvas, Rect rect, PaintStyle style, double radius) {
  if (!rect.isFinite || rect.isEmpty || style.notCanDraw) {
    return;
  }
  final safeRadius = radius.isFinite && radius > 0 ? radius : 0.0;
  final rrect = RRect.fromRectAndRadius(rect, Radius.circular(safeRadius));
  if (style.shadow.isNotEmpty) {
    for (final s in style.shadow) {
      canvas.drawRRect(rrect.shift(s.offset).inflate(s.spreadRadius), s.toPaint());
    }
  }
  if (style.canDrawArea) {
    final shader = style.fillGradient?.createShader(rect);
    canvas.drawRRect(rrect, style.asPaint(false, shader: shader));
  }
  if (style.canDrawStroke) {
    final shader = style.strokeGradient?.createShader(rect);
    canvas.drawRRect(rrect, style.asPaint(true, shader: shader));
  }
}
