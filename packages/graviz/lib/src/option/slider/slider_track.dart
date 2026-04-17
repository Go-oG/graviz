import 'dart:math' as math;

import 'package:graviz/graviz.dart';

abstract interface class SliderTrack {
  const SliderTrack();

  void draw(Canvas2 canvas, SliderBuildContext context);
}

class DefaultSliderTrack implements SliderTrack {
  /// 轨道绘制样式
  final PaintStyle? trackStyle;

  /// 根据部件与交互状态动态解析绘制样式
  final SliderStyleResolver? styleResolver;

  const DefaultSliderTrack({this.trackStyle, this.styleResolver});

  @override
  void draw(Canvas2 canvas, SliderBuildContext context) {
    final rect = context.trackRect;
    final style = context.styleOf(SliderPart.track, style: trackStyle, styleResolver: styleResolver);
    drawSliderRRect(canvas, rect, style, math.min(rect.width, rect.height) / 2);
  }
}
