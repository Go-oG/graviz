import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';
import 'package:quiver/collection.dart';

enum StyleType {
  side,
  fill,
  both;

  bool get allowSide => this == side || this == both;

  bool get allowFill => this == fill || this == both;
}

abstract class Style implements Lerpable<Style> {
  const Style();

  Style withAlpha(double alpha);

  @override
  Style lerpTo(covariant Style end, double factor);

  bool get canDraw;

  bool get notCanDraw => !canDraw;

  Color? get pickColor;
}

abstract class StyleCacher {
  static final LruMap<String, PaintStyle> _styleMap = LruMap(maximumSize: 50);
  static final LruMap<Color, PaintStyle> _fillMap = LruMap(maximumSize: 50);
  static final LruMap<String, PaintStyle> _strokeMap = LruMap(maximumSize: 50);

  StyleCacher._();

  static PaintStyle get(Color color, {double strokeWidth = 1}) {
    final s = _keyOf(color, strokeWidth);
    final style = _styleMap[s];
    if (style != null) {
      return style;
    }
    final ss = PaintStyle(strokeColor: color, fillColor: color, strokeWidth: strokeWidth);
    _styleMap[s] = ss;
    return ss;
  }

  static PaintStyle fill(Color color) {
    final style = _fillMap[color];
    if (style != null) {
      return style;
    }
    final ss = PaintStyle(strokeColor: null, fillColor: color);
    _fillMap[color] = ss;
    return ss;
  }

  static PaintStyle stroke(Color color, {double strokeWidth = 1}) {
    final s = _keyOf(color, strokeWidth);
    final style = _strokeMap[s];
    if (style != null) {
      return style;
    }
    final ss = PaintStyle(strokeColor: color, fillColor: null, strokeWidth: strokeWidth);
    _strokeMap[s] = ss;
    return ss;
  }

  static String _keyOf(Color color, [double strokeWidth = 1]) {
    return 'c:${ColorUtil.toHex(color)}:sw:${strokeWidth.toStringAsFixed(3)}';
  }
}

abstract class PaintCacher {
  PaintCacher._();

  static final areaPaint = Paint()
    ..isAntiAlias = true
    ..filterQuality = FilterQuality.none
    ..style = PaintingStyle.fill;

  static final linePaint = Paint()
    ..isAntiAlias = true
    ..style = PaintingStyle.stroke;

  static final pointPaint = Paint()..strokeCap = StrokeCap.round;

  static final shadowPaint = Paint()
    ..isAntiAlias = true
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  static final colorPaint = Paint()
    ..isAntiAlias = true
    ..style = PaintingStyle.fill;
}
