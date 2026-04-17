import 'dart:math' as math;

import 'package:graviz/graviz.dart';

abstract interface class SliderSelection {
  const SliderSelection();

  void draw(Canvas2 canvas, SliderBuildContext context);
}

class DefaultSliderSelection implements SliderSelection {
  /// 选择区域绘制样式
  final PaintStyle? selectionStyle;

  const DefaultSliderSelection({this.selectionStyle});

  @override
  void draw(Canvas2 canvas, SliderBuildContext context) {
    final rect = context.selectionRect;
    final style = context.styleOf(SliderPart.selection, style: selectionStyle);
    drawSliderRRect(canvas, rect, style, math.min(rect.width, rect.height) / 2);
  }
}
