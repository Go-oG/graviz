import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quiver/collection.dart';

class LabelStyle extends Style {
  final bool show;
  final Angle rotate;
  final TextStyle textStyle;
  final int maxLines;
  final int maxLength;
  final BoxDecoration? decoration;
  final TextOverflow overFlow;
  final String? ellipsis;
  final double textScale;
  final double? maxWidth;
  final double? maxHeight;
  final double lineMargin;
  final GuideLine? guideLine;
  final double minAngle;
  final TextAlign textAlign;
  final AxisDir direction;
  final Alignment rotateAlign;

  const LabelStyle({
    this.show = true,
    this.rotate = Angle.zero,
    this.textStyle = const TextStyle(color: Color(0xFF000000), fontSize: 15),
    this.maxLines = 10000000000,
    this.maxLength = 10000000000,
    this.decoration,
    this.overFlow = TextOverflow.ellipsis,
    this.rotateAlign = Alignment.center,
    this.ellipsis,
    this.textScale = 1.0,
    this.maxWidth,
    this.maxHeight,
    this.textAlign = TextAlign.center,
    this.direction = AxisDir.horizontal,
    this.guideLine,
    this.lineMargin = 4,
    this.minAngle = 0,
  });

  static const hidden = LabelStyle(show: false);

  factory LabelStyle.text({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    String? fontFamily,
    double? height,
    double? letterSpacing,
    bool show = true,
    Angle rotate = Angle.zero,
    int maxLines = 10000000000,
    int maxLength = 10000000000,
    BoxDecoration? decoration,
    TextOverflow overFlow = TextOverflow.ellipsis,
    Alignment rotateAlign = Alignment.center,
    String? ellipsis,
    double textScale = 1.0,
    double? maxWidth,
    double? maxHeight,
    TextAlign textAlign = TextAlign.center,
    AxisDir direction = AxisDir.horizontal,
    GuideLine? guideLine,
    double lineMargin = 4,
    double minAngle = 0,
  }) {
    return LabelStyle(
      show: show,
      rotate: rotate,
      textStyle: TextStyle(
        color: color ?? const Color(0xFF000000),
        fontSize: fontSize ?? 15,
        fontWeight: fontWeight,
        fontFamily: fontFamily,
        height: height,
        letterSpacing: letterSpacing,
      ),
      maxLines: maxLines,
      maxLength: maxLength,
      decoration: decoration,
      overFlow: overFlow,
      rotateAlign: rotateAlign,
      ellipsis: ellipsis,
      textScale: textScale,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      textAlign: textAlign,
      direction: direction,
      guideLine: guideLine,
      lineMargin: lineMargin,
      minAngle: minAngle,
    );
  }

  LabelStyle copyWith({
    bool? show,
    Angle? rotate,
    TextStyle? textStyle,
    int? maxLines,
    int? maxLength,
    BoxDecoration? decoration,
    TextOverflow? overFlow,
    Alignment? rotateAlign,
    String? ellipsis,
    double? textScale,
    double? maxWidth,
    double? maxHeight,
    TextAlign? textAlign,
    AxisDir? direction,
    GuideLine? guideLine,
    double? lineMargin,
    double? minAngle,
  }) {
    return LabelStyle(
      show: show ?? this.show,
      rotate: rotate ?? this.rotate,
      textStyle: textStyle ?? this.textStyle,
      maxLines: maxLines ?? this.maxLines,
      maxLength: maxLength ?? this.maxLength,
      decoration: decoration ?? this.decoration,
      overFlow: overFlow ?? this.overFlow,
      rotateAlign: rotateAlign ?? this.rotateAlign,
      ellipsis: ellipsis ?? this.ellipsis,
      textScale: textScale ?? this.textScale,
      maxWidth: maxWidth ?? this.maxWidth,
      maxHeight: maxHeight ?? this.maxHeight,
      textAlign: textAlign ?? this.textAlign,
      direction: direction ?? this.direction,
      guideLine: guideLine ?? this.guideLine,
      lineMargin: lineMargin ?? this.lineMargin,
      minAngle: minAngle ?? this.minAngle,
    );
  }

  @override
  Style lerpTo(covariant LabelStyle end, double factor) {
    final t = factor.isFinite ? factor.clamp(0.0, 1.0).toDouble() : 0.0;
    final useEnd = t >= 0.5;
    return LabelStyle(
      show: useEnd ? end.show : show,
      rotate: Angle.radians(lerpDouble(rotate.radians, end.rotate.radians, t)!),
      textStyle: TextStyle.lerp(textStyle, end.textStyle, t)!,
      maxLines: useEnd ? end.maxLines : maxLines,
      maxLength: useEnd ? end.maxLength : maxLength,
      decoration: BoxDecoration.lerp(decoration, end.decoration, t),
      overFlow: useEnd ? end.overFlow : overFlow,
      rotateAlign: Alignment.lerp(rotateAlign, end.rotateAlign, t)!,
      ellipsis: useEnd ? end.ellipsis : ellipsis,
      textScale: lerpDouble(textScale, end.textScale, t)!,
      maxWidth: lerpDouble(maxWidth, end.maxWidth, t),
      maxHeight: lerpDouble(maxHeight, end.maxHeight, t),
      textAlign: useEnd ? end.textAlign : textAlign,
      direction: useEnd ? end.direction : direction,
      guideLine: useEnd ? end.guideLine : guideLine,
      lineMargin: lerpDouble(lineMargin, end.lineMargin, t)!,
      minAngle: lerpDouble(minAngle, end.minAngle, t)!,
    );
  }

  @override
  bool get canDraw => show;

  @override
  Color? get pickColor => textStyle.color;

  ///文本测量结果缓存；轴标签/标题在布局中会重复测量同一批文本
  static final _measureCache = LruMap<(String, TextStyle, int, double), Size>(maximumSize: 1024);

  Size measure(String text, {num maxWidth = double.infinity}) {
    if (text.isEmpty) {
      return Size.zero;
    }
    final limit = maxWidth.toDouble();
    final key = (text, textStyle, maxLines, limit);
    final cached = _measureCache[key];
    if (cached != null) {
      return cached;
    }
    var painter = textStyle.toPainter(text, maxLines: maxLines);
    painter.layout(maxWidth: limit);
    final size = painter.size;
    painter.dispose();
    _measureCache[key] = size;
    return size;
  }

  @override
  LabelStyle withAlpha(double alpha) {
    return copyWith(
      textStyle: textStyle.copyWith(
        color: textStyle.color?.withValues(alpha: alpha),
      ),
      decoration: decoration?.copyWith(
        color: decoration?.color?.withValues(alpha: alpha),
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is LabelStyle &&
            runtimeType == other.runtimeType &&
            show == other.show &&
            rotate == other.rotate &&
            textStyle == other.textStyle &&
            maxLines == other.maxLines &&
            maxLength == other.maxLength &&
            decoration == other.decoration &&
            overFlow == other.overFlow &&
            ellipsis == other.ellipsis &&
            textScale.equal(other.textScale) &&
            maxWidth == other.maxWidth &&
            maxHeight == other.maxHeight &&
            lineMargin.equal(other.lineMargin) &&
            guideLine == other.guideLine &&
            minAngle.equal(other.minAngle) &&
            textAlign == other.textAlign &&
            direction == other.direction &&
            rotateAlign == other.rotateAlign;
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      show,
      rotate,
      textStyle,
      maxLines,
      maxLength,
      decoration,
      overFlow,
      ellipsis,
      textScale,
      maxWidth,
      maxHeight,
      lineMargin,
      guideLine,
      minAngle,
      textAlign,
      direction,
      rotateAlign,
    );
  }
}
