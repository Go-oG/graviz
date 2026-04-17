import 'dart:ui';

import 'package:graviz/graviz.dart';

/// 横向平移防重叠转换。
/// 对发生碰撞的标签沿 X 轴逐步右移，直到不重叠或达到迭代上限
class ShiftXOverlapTransform extends LabelTransform {
  final double step;
  final int maxIterationCount;

  const ShiftXOverlapTransform({this.step = 2, this.maxIterationCount = 50});

  @override
  List<Object?> get props => [step, maxIterationCount];

  @override
  void transform(MarkView view, Iterable<MarkElement> elements, Boundary viewport) {
    final tree = labelTree();

    for (final current in visibleLabelsOf(elements)) {
      int iter = 0;
      while (tree.hasCollides(current.labelBounds) && iter < maxIterationCount) {
        current.update(position: Offset(current.offset.x + step, current.offset.y));
        iter++;
      }
      tree.add(current);
    }
  }
}
