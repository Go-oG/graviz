import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

///弹性布局 类似 LinearLayout
class SpaceFlex extends SpaceComposition {
  final List<FlexItem> children;
  final Direction direction;
  final double gap;

  SpaceFlex({
    required List<FlexItem> children,
    this.direction = Direction.h,
    this.gap = 0,
    super.id,
    super.padding,
  }) : children = List.unmodifiable(children);

  factory SpaceFlex.row(
    List<String> coordIds, {
    List<double>? ratios,
    double gap = 0,
    String? id,
    EdgeInsets padding = EdgeInsets.zero,
  }) {
    return SpaceFlex(
      id: id,
      direction: Direction.h,
      gap: gap,
      padding: padding,
      children: [
        for (var i = 0; i < coordIds.length; i++)
          FlexItem(
            composition: CoordComposition(coordIds[i]),
            ratio: ratios != null && i < ratios.length ? ratios[i] : 1,
          ),
      ],
    );
  }

  factory SpaceFlex.column(
    List<String> coordIds, {
    List<double>? ratios,
    double gap = 0,
    String? id,
    EdgeInsets padding = EdgeInsets.zero,
  }) {
    return SpaceFlex(
      id: id,
      direction: Direction.v,
      gap: gap,
      padding: padding,
      children: [
        for (var i = 0; i < coordIds.length; i++)
          FlexItem(
            composition: CoordComposition(coordIds[i]),
            ratio: ratios != null && i < ratios.length ? ratios[i] : 1,
          ),
      ],
    );
  }

  @override
  ViewNode buildCompositionTree(
    Context context,
    Map<String, ViewNode> coordViewMap,
  ) {
    final horizontal = _isHorizontal(direction);
    final reverse = direction == Direction.rtl || direction == Direction.btt;
    final safeGap = gap.isFinite && gap > 0 ? gap : 0.0;
    final ll = LinearLayout(context, padding: padding)
      ..orientation = horizontal ? AxisDir.horizontal : AxisDir.vertical;

    for (var i = 0; i < children.length; i++) {
      final index = reverse ? children.length - 1 - i : i;
      final entry = children[index];
      final childView = entry.composition.buildCompositionTree(
        context,
        coordViewMap,
      );
      final hasGapAfter = i < children.length - 1;
      final weight = entry.ratio.isFinite && entry.ratio > 0 ? entry.ratio : 0.0;
      final childPadding = entry.composition.padding;
      final lp = LinearLayoutParams(
        width: horizontal ? SizeParams.exactly(0) : const SizeParams.match(),
        height: horizontal ? const SizeParams.match() : SizeParams.exactly(0),
        weight: weight,
        rightMargin: horizontal && hasGapAfter ? safeGap : 0,
        bottomMargin: !horizontal && hasGapAfter ? safeGap : 0,
        leftPadding: childPadding.left,
        topPadding: childPadding.top,
        rightPadding: childPadding.right,
        bottomPadding: childPadding.bottom,
      );
      ll.addViewInner(childView, relayout: false, layoutParams: lp);
    }
    return ll;
  }

  bool _isHorizontal(Direction direction) {
    return direction == Direction.ltr ||
        direction == Direction.rtl ||
        direction == Direction.h;
  }
}

class FlexItem {
  final Composition composition;
  final double ratio;

  const FlexItem({required this.composition, this.ratio = 1});
}
