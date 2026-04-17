import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

///重叠布局 类似FrameLayout
class SpaceLayer extends SpaceComposition {
  final List<LayerItem> children;

  SpaceLayer({required List<LayerItem> children, super.id, super.padding}) : children = List.unmodifiable(children);

  @override
  ViewNode buildCompositionTree(Context context, Map<String, ViewNode> coordViewMap) {
    final fl = FrameLayout(context, padding: padding);
    for (var item in children) {
      final childView = item.child.buildCompositionTree(context, coordViewMap);
      final childPadding = item.child.padding;
      final lp = FrameLayoutParams(
        width: item.width,
        height: item.height,
        gravity: item.align,
        offset: item.offset,
        leftMargin: item.margin.left,
        topMargin: item.margin.top,
        rightMargin: item.margin.right,
        bottomMargin: item.margin.bottom,
        leftPadding: childPadding.left,
        topPadding: childPadding.top,
        rightPadding: childPadding.right,
        bottomPadding: childPadding.bottom,
      );
      fl.addViewInner(childView, relayout: false, layoutParams: lp);
    }
    return fl;
  }
}

class LayerItem {
  final Composition child;
  final Gravity align;
  final Offset offset;
  final SizeParams width;
  final SizeParams height;
  final EdgeInsets margin;

  const LayerItem({
    required this.child,
    this.align = Gravity.leftTop,
    this.offset = Offset.zero,
    this.width = const SizeParams.match(),
    this.height = const SizeParams.match(),
    this.margin = EdgeInsets.zero,
  });
}
