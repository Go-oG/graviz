import 'dart:ui';

import 'package:graviz/graviz.dart';

/// 隐藏重叠标签转换。
/// 逐个放置标签，遇到已放置标签发生碰撞时直接跳过当前标签。
class HideOverlapTransform extends LabelTransform {
  const HideOverlapTransform();

  @override
  void transform(MarkView view, Iterable<MarkElement> elements, Boundary viewport) {
    final tree = RTree<Rect>((bounds) => bounds);
    for (final label in visibleLabelsOf(elements)) {
      final bounds = label.labelBounds;
      label.show = tree.searchSingle(bounds, bounds.overlaps) == null;
      if (label.show) {
        tree.add(bounds);
      }
    }
  }
}
