import 'dart:ui';

import 'package:graviz/graviz.dart';

/// 纵向平移防重叠转换。
/// 对发生碰撞的标签沿 Y 轴逐步下移，直到不重叠或达到迭代上限。
class ShiftYOverlapTransform extends LabelTransform {
  /// 每次尝试下移的像素步长
  final double step;

  /// 单个标签最多尝试平移的次数
  final int maxIterationCount;

  const ShiftYOverlapTransform({this.step = 2, this.maxIterationCount = 20});

  @override
  List<Object?> get props => [step, maxIterationCount];

  @override
  void transform(MarkView view, Iterable<MarkElement> elements, Boundary viewport) {
    final tree = labelTree();

    for (final current in visibleLabelsOf(elements)) {
      int iter = 0;

      while (tree.hasCollides(current.labelBounds) && iter < maxIterationCount) {
        current.update(position: Offset(current.offset.x, current.offset.y + step));
        iter++;
      }
      tree.add(current);
    }
  }
}
