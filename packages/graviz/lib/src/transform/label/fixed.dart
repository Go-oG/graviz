import 'package:graviz/graviz.dart';

/// 固定步长防重叠转换。
/// 以固定偏移尝试移动标签，并确保最终标签仍落在视图边界内。
class FixedOverlapTransform extends LabelTransform {
  /// 单个标签最多尝试移动的次数
  final int maxIterations;

  /// 每次尝试移动的像素步长
  final double shiftStep;

  /// 标签与视图边界之间保留的最小内边距
  final double padding;

  const FixedOverlapTransform({this.maxIterations = 5, this.shiftStep = 2.0, this.padding = 1.0});

  @override
  List<Object?> get props => [maxIterations, shiftStep, padding];

  @override
  void transform(MarkView view, Iterable<MarkElement> elements, Boundary viewport) {
    final tree = labelTree();
    for (final label in labelsOf(elements)) {
      label.show = true;
      int iteCount = 0;
      while (iteCount < maxIterations && tree.hasCollides(label.labelBounds)) {
        final offset = label.offset.translate(shiftStep, shiftStep);
        label.update(position: offset);
        iteCount++;
      }
      if (tree.hasCollides(label.labelBounds)) {
        label.show = false;
        continue;
      }
      _adjustToView(label, viewport);
      if (tree.hasCollides(label.labelBounds)) {
        label.show = false;
        continue;
      }
      tree.add(label);
    }
  }

  void _adjustToView(Text2 label, Boundary viewSize) {
    final box = viewSize.asRect.deflate(padding);
    if (box.isEmpty) return;

    final bounds = label.labelBounds;
    double dx = 0;
    double dy = 0;
    if (bounds.left < box.left) {
      dx = box.left - bounds.left;
    } else if (bounds.right > box.right) {
      dx = box.right - bounds.right;
    }
    if (bounds.top < box.top) {
      dy = box.top - bounds.top;
    } else if (bounds.bottom > box.bottom) {
      dy = box.bottom - bounds.bottom;
    }
    if (dx != 0 || dy != 0) {
      label.update(position: label.offset.translate(dx, dy));
    }
  }
}
