import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

class PaintStyle extends Style {
  static const empty = PaintStyle(strokeWidth: 0, strokeColor: null, fillColor: null);
  final Color? strokeColor;
  final double strokeWidth;
  final Gradient? strokeGradient;
  final StrokeCap strokeCap;
  final StrokeJoin strokeJoin;
  final Color? fillColor;
  final Gradient? fillGradient;
  final List<BoxShadow> shadow;

  static PaintStyle from(Color c, StyleType styleType, {double strokeWidth = 1}) {
    if (styleType == StyleType.both) {
      return StyleCacher.get(c, strokeWidth: strokeWidth);
    }
    if (styleType == StyleType.side) {
      return StyleCacher.stroke(c, strokeWidth: strokeWidth);
    }
    return StyleCacher.fill(c);
  }

  const PaintStyle({
    this.strokeColor = const Color(0xFF000000),
    this.strokeWidth = 1,
    this.strokeCap = StrokeCap.butt,
    this.strokeJoin = StrokeJoin.miter,
    this.strokeGradient,
    this.fillColor,
    this.fillGradient,
    this.shadow = const [],
  });

  const PaintStyle.fill({this.fillColor, this.fillGradient, this.shadow = const []})
    : strokeColor = null,
      strokeWidth = 0,
      strokeCap = StrokeCap.butt,
      strokeJoin = StrokeJoin.miter,
      strokeGradient = null;

  const PaintStyle.stroke({
    this.strokeColor = const Color(0xFF000000),
    this.strokeGradient,
    this.shadow = const [],
    this.strokeWidth = 1,
    this.strokeCap = StrokeCap.butt,
    this.strokeJoin = StrokeJoin.miter,
  }) : fillColor = null,
       fillGradient = null;

  @override
  PaintStyle lerpTo(PaintStyle end, double factor) {
    return PaintStyle(
      strokeColor: Color.lerp(strokeColor, end.strokeColor, factor),
      strokeGradient: Gradient.lerp(strokeGradient, end.strokeGradient, factor),
      strokeWidth: lerpDouble(strokeWidth, end.strokeWidth, factor)!,
      strokeCap: end.strokeCap,
      strokeJoin: end.strokeJoin,
      fillColor: Color.lerp(fillColor, end.fillColor, factor),
      fillGradient: Gradient.lerp(fillGradient, end.fillGradient, factor),
      shadow: BoxShadow.lerpList(shadow, end.shadow, factor) ?? const [],
    );
  }

  @override
  Color? get pickColor {
    var c = fillColor ?? strokeColor;
    if (c != null) {
      return c;
    }
    c = fillGradient?.colors.firstOrNull;
    if (c != null) {
      return c;
    }
    return strokeGradient?.colors.firstOrNull;
  }

  PaintStyle copyWith({
    Color? strokeColor,
    double? strokeWidth,
    StrokeCap? strokeCap,
    StrokeJoin? strokeJoin,
    Gradient? strokeGradient,
    double? strokeSmooth,
    Color? fillColor,
    Gradient? fillGradient,
    List<BoxShadow>? shadow,
  }) {
    return PaintStyle(
      strokeColor: strokeColor ?? this.strokeColor,
      strokeWidth: strokeWidth ?? this.strokeWidth,
      strokeCap: strokeCap ?? this.strokeCap,
      strokeJoin: strokeJoin ?? this.strokeJoin,
      strokeGradient: strokeGradient ?? this.strokeGradient,
      fillColor: fillColor ?? this.fillColor,
      fillGradient: fillGradient ?? this.fillGradient,
      shadow: shadow ?? this.shadow,
    );
  }

  @override
  PaintStyle withAlpha(double alpha) {
    return copyWith(
      strokeColor: strokeColor?.withValues(alpha: alpha),
      strokeGradient: strokeGradient?.withOpacity(alpha),
      fillColor: fillColor?.withValues(alpha: alpha),
      shadow: shadow.map((e) => e.copyWith(color: e.color.withValues(alpha: alpha))).toList(),
      fillGradient: fillGradient?.withOpacity(alpha),
    );
  }

  @override
  bool get canDraw => canDrawArea || canDrawStroke;

  bool get canDrawStroke {
    return strokeWidth > 0 && (strokeColor != null || strokeGradient != null);
  }

  bool get canDrawArea {
    return fillColor != null || fillGradient != null;
  }

  bool get strokeSameArea {
    final sc = strokeColor;
    final sg = strokeGradient;

    final ac = fillColor;
    final ag = fillGradient;

    if (strokeWidth <= 0) {
      return true;
    }
    if (ac == null && ag == null) {
      return true;
    }
    if (sc == null && sg == null) {
      return true;
    }
    final a = sg ?? sc;
    final b = ag ?? ac;

    if (a == null || b == null) {
      return true;
    }
    return a == b;
  }

  /// 判断当前样式能否将整体透明度直接合入颜色
  ///
  /// 渐变或阴影需要保留整体合成，填充与描边同时绘制时也返回 false
  /// 后者逐画笔设置透明度会改变重叠区域的颜色，因此必须使用 [Canvas.saveLayer]
  bool get canInlineAlpha {
    if (shadow.isNotEmpty || fillGradient != null || strokeGradient != null) {
      return false;
    }
    return !(canDrawArea && canDrawStroke);
  }

  /// 返回将填充色和描边色的原有透明度分别乘以 [factor] 后的样式
  ///
  /// 缺失的颜色保持为空，其余样式属性保持不变，不修改传入的 [style]
  /// 仅在确认允许直接合并透明度后使用，不负责缩放渐变或阴影的透明度
  PaintStyle scaleStyleAlpha(double factor) {
    final strokeColor = this.strokeColor;
    final fillColor = this.fillColor;
    final strokeBaseAlpha = strokeColor?.a ?? 0;
    final fillBaseAlpha = fillColor?.a ?? 0;
    return copyWith(
      strokeColor: strokeColor?.withValues(alpha: strokeBaseAlpha * factor),
      fillColor: fillColor?.withValues(alpha: fillBaseAlpha * factor),
    );
  }

  Paint asPaint(bool stroke, {Shader? shader, StyleFilter? styleFilter, double? strokeWidth}) {
    Paint paint;
    if (stroke) {
      paint = PaintCacher.linePaint;
    } else {
      paint = PaintCacher.areaPaint;
    }
    paint.shader = null;
    paint.colorFilter = null;
    paint.imageFilter = null;
    paint.maskFilter = null;
    paint.blendMode = BlendMode.srcOver;
    paint.filterQuality = FilterQuality.none;
    paint.invertColors = false;
    paint.strokeMiterLimit = 4.0;
    paint.isAntiAlias = true;
    // 默认重置为不透明白色，避免前一次绘制的 alpha 残留并调制当前渐变着色器
    paint.color = const Color(0xFFFFFFFF);

    if (stroke) {
      if (strokeColor != null) {
        paint.color = strokeColor!;
      } else if (strokeGradient == null && fillColor != null) {
        paint.color = fillColor!;
      }
      paint.strokeWidth = (strokeWidth != null && strokeWidth >= 0) ? strokeWidth : this.strokeWidth;
      paint.strokeCap = strokeCap;
      paint.strokeJoin = strokeJoin;
    } else {
      if (fillColor != null) {
        paint.color = fillColor!;
      }
    }

    paint.shader = shader;
    if (styleFilter != null) {
      paint = styleFilter.apply(paint);
    }
    paint.style = stroke ? PaintingStyle.stroke : PaintingStyle.fill;
    return paint;
  }

  static PaintStyle lerp(PaintStyle a, PaintStyle b, double t) => a.lerpTo(b, t);

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is PaintStyle &&
            runtimeType == other.runtimeType &&
            strokeColor == other.strokeColor &&
            strokeWidth.equal(other.strokeWidth) &&
            strokeGradient == other.strokeGradient &&
            strokeCap == other.strokeCap &&
            strokeJoin == other.strokeJoin &&
            fillColor == other.fillColor &&
            fillGradient == other.fillGradient &&
            listEquals(shadow, other.shadow);
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      strokeColor,
      strokeWidth,
      strokeGradient,
      strokeCap,
      strokeJoin,
      fillColor,
      fillGradient,
      Object.hashAll(shadow),
    );
  }
}
