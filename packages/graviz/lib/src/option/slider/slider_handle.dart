import 'dart:math' as math;

import 'package:graviz/graviz.dart';

abstract interface class SliderHandle {
  const SliderHandle();

  double get handleSize;

  void draw(Canvas2 canvas, SliderBuildContext context, SliderPart part);
}

class DefaultSliderHandle implements SliderHandle {
  /// 手柄尺寸
  @override
  final double handleSize;

  /// 起止手柄绘制样式
  final PaintStyle? handleStyle;

  /// 根据部件与交互状态动态解析绘制样式
  final SliderStyleResolver? styleResolver;

  const DefaultSliderHandle({this.handleSize = 10, this.handleStyle, this.styleResolver}) : assert(handleSize >= 0);

  @override
  void draw(Canvas2 canvas, SliderBuildContext context, SliderPart part) {
    final rect = context.rectOf(part);
    final style = context.styleOf(part, style: handleStyle, styleResolver: styleResolver);
    drawSliderRRect(canvas, rect, style, math.min(rect.width, rect.height) / 2);
  }
}
