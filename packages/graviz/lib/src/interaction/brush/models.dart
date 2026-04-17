import 'dart:ui';

///当前拖拽的是哪个位置的数据
enum BrushHitPart {
  none,
  background,
  selection,
  top,
  right,
  bottom,
  left,
  topLeft,
  topRight,
  bottomRight,
  bottomLeft;

  /// 是否为可调整选区边界的控制点
  bool get isHandle => switch (this) {
    top || right || bottom || left || topLeft || topRight || bottomRight || bottomLeft => true,
    none || background || selection => false,
  };
}

enum BrushFinalizeAction {
  none,
  created,
  updated,
}

class BrushFinalizeResult {
  final Rect? rect;
  final BrushFinalizeAction action;

  const BrushFinalizeResult({required this.rect, required this.action});
}
