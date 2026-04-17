import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

final class BrushUtil {
  BrushUtil._();

  static Rect normalizeBrushRect(Offset a, Offset b, Rect extent) {
    final ax = a.dx.clamp(extent.left, extent.right).toDouble();
    final bx = b.dx.clamp(extent.left, extent.right).toDouble();
    final ay = a.dy.clamp(extent.top, extent.bottom).toDouble();
    final by = b.dy.clamp(extent.top, extent.bottom).toDouble();
    return Rect.fromLTRB(
      math.min(ax, bx),
      math.min(ay, by),
      math.max(ax, bx),
      math.max(ay, by),
    );
  }

  static Rect applyBrushMode(Rect rect, Rect extent, BrushMode mode) {
    switch (mode) {
      case BrushMode.xy:
        return rect;
      case BrushMode.x:
        return Rect.fromLTRB(rect.left, extent.top, rect.right, extent.bottom);
      case BrushMode.y:
        return Rect.fromLTRB(extent.left, rect.top, extent.right, rect.bottom);
    }
  }

  /// 获取指定 brush 模式下有效的控制点
  static Set<BrushHitPart> effectiveHandlesForMode(BrushMode mode, Set<BrushHitPart> handles) {
    switch (mode) {
      case BrushMode.x:
        return handles.where((part) {
          return part == BrushHitPart.left || part == BrushHitPart.right || part == BrushHitPart.selection;
        }).toSet();
      case BrushMode.y:
        return handles.where((part) {
          return part == BrushHitPart.top || part == BrushHitPart.bottom || part == BrushHitPart.selection;
        }).toSet();
      case BrushMode.xy:
        return handles;
    }
  }

  static Rect clampRectToExtent(Rect rect, Rect extent) {
    double left = rect.left;
    double right = rect.right;
    double top = rect.top;
    double bottom = rect.bottom;

    if (rect.width >= extent.width) {
      left = extent.left;
      right = extent.right;
    } else if (left < extent.left) {
      final dx = extent.left - left;
      left = extent.left;
      right += dx;
    } else if (right > extent.right) {
      final dx = extent.right - right;
      left += dx;
      right = extent.right;
    }

    if (rect.height >= extent.height) {
      top = extent.top;
      bottom = extent.bottom;
    } else if (top < extent.top) {
      final dy = extent.top - top;
      top = extent.top;
      bottom += dy;
    } else if (bottom > extent.bottom) {
      final dy = extent.bottom - bottom;
      top += dy;
      bottom = extent.bottom;
    }

    return Rect.fromLTRB(left, top, right, bottom);
  }
}
