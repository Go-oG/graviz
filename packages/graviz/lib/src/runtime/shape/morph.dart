import 'dart:ui';

import 'package:graviz/graviz.dart';

final class MorphState {
  final Path path;
  final PaintStyle? style;
  final double fillOpacity;
  final double strokeOpacity;

  MorphState({required this.path, this.style, double fillOpacity = 1, double strokeOpacity = 1})
    : fillOpacity = fillOpacity.clamp(0.0, 1.0),
      strokeOpacity = strokeOpacity.clamp(0.0, 1.0);
}

/// 保存一对简单图形的参数，采样时不创建 Path 或临时 Shape
abstract class NativeShapeTween {
  void update(double t);

  void draw(Canvas2 canvas, Paint paint);

  /// 返回当前进度下的紧凑几何包围盒，供 drawNativeTween 精确限定 saveLayer 范围
  Rect? get currentBounds => null;
}

/// 同一图表内的边界版本，仅几何、变换和影响边界的样式变化时递增
class BoundsVersion {
  int _version = 0;

  int get version => _version;

  void invalidate() => _version++;
}
