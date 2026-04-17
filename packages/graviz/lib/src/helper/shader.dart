import 'dart:ui';

/// 路径渐变色的着色区域模式
enum ShaderRectMode {
  /// 使用整个内容区域
  plot,

  /// 使用Shape自身 box 区域
  shapeBounds,

  /// 使用Shape自身宽度，纵向覆盖整个 plot
  shapeWidth,

  /// 使用Shape自身高度，横向覆盖整个 plot
  shapeHeight,
}

final class ShaderRectUtil {
  ShaderRectUtil._();

  static Rect? shaderRect(ShaderRectMode mode, Size contentSize, Rect? bounds) {
    return switch (mode) {
      ShaderRectMode.plot => Offset.zero & contentSize,
      ShaderRectMode.shapeBounds => null,
      ShaderRectMode.shapeHeight => _heightShaderRect(contentSize, bounds),
      ShaderRectMode.shapeWidth => _widthShaderRect(contentSize, bounds),
    };
  }

  static Rect? _heightShaderRect(Size contentSize, Rect? bounds) {
    if (bounds == null) {
      return null;
    }
    final plot = Offset.zero & contentSize;
    return Rect.fromLTRB(plot.left, bounds.top, plot.right, bounds.bottom);
  }

  static Rect? _widthShaderRect(Size contentSize, Rect? bounds) {
    if (bounds == null) {
      return null;
    }
    final plot = Offset.zero & contentSize;
    return Rect.fromLTRB(bounds.left, plot.top, bounds.right, plot.bottom);
  }
}
