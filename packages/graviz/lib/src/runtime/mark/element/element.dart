import 'dart:ui' show ColorFilter, Offset;

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

abstract class Element with NodeStateMix implements Disposable {
  static int _drawOrderVersion = 0;
  static int _nextInstanceId = 0;

  @internal
  static int get drawOrderVersion => _drawOrderVersion;

  final Context context;

  Fun1<Element>? repaintFun;

  ColorFilter? _colorFilter;

  int _level = 0;

  int _drawOrder = 0;

  int get drawOrder => _drawOrder;

  set drawOrder(int value) {
    if (_drawOrder != value) {
      _drawOrder = value;
      _drawOrderVersion++;
    }
  }

  /// 为 HashGridStore 提供全局唯一且无碰撞的稳定键，惰性生成以避免额外内存占用
  @internal
  late final String hashGridKey = 'e${_nextInstanceId++}';

  Element({required this.context, this.repaintFun});

  void invalidate() {
    repaintFun?.call(this);
  }

  void draw(Canvas2 canvas, [Boundary? viewPort]);

  @override
  void dispose() {
    repaintFun = null;
  }

  Boundary get boundary;

  bool contains(Offset offset, {double accuracy = 1e-9}) => boundary.contains(offset, accuracy: accuracy);

  set colorFilter(ColorFilter? colorFilter) {
    if (_colorFilter == null && colorFilter == null) {
    } else {
      if (colorFilter != _colorFilter) {
        _colorFilter = colorFilter;
      }
    }
  }

  ColorFilter? get colorFilter => _colorFilter;

  void clearColorFilter() => colorFilter = null;

  bool setLevel(int level) {
    if (_level != level) {
      _level = level;
      return onLevelChange(level);
    }
    return false;
  }

  int get level => _level;

  @protected
  bool onLevelChange(int level) {
    return false;
  }
}
