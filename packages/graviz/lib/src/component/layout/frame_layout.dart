import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

class FrameLayoutParams extends LayoutParams {
  Offset offset;

  FrameLayoutParams({
    SizeParams width = const SizeParams.match(),
    SizeParams height = const SizeParams.match(),
    double weight = -1,
    Gravity gravity = Gravity.leftTop,
    this.offset = Offset.zero,
    double leftMargin = 0,
    double topMargin = 0,
    double rightMargin = 0,
    double bottomMargin = 0,
    double leftPadding = 0,
    double topPadding = 0,
    double rightPadding = 0,
    double bottomPadding = 0,
  }) : super(
         width,
         height,
         weight: weight,
         gravity: gravity,
         leftMargin: leftMargin,
         topMargin: topMargin,
         rightMargin: rightMargin,
         bottomMargin: bottomMargin,
         leftPadding: leftPadding,
         topPadding: topPadding,
         rightPadding: rightPadding,
         bottomPadding: bottomPadding,
       );

  FrameLayoutParams.match({
    double weight = -1,
    Gravity gravity = Gravity.leftTop,
    this.offset = Offset.zero,
    double leftMargin = 0,
    double topMargin = 0,
    double rightMargin = 0,
    double bottomMargin = 0,
    double leftPadding = 0,
    double topPadding = 0,
    double rightPadding = 0,
    double bottomPadding = 0,
  }) : super.matchAll(
         weight: weight,
         gravity: gravity,
         leftMargin: leftMargin,
         topMargin: topMargin,
         rightMargin: rightMargin,
         bottomMargin: bottomMargin,
         leftPadding: leftPadding,
         topPadding: topPadding,
         rightPadding: rightPadding,
         bottomPadding: bottomPadding,
       );

  FrameLayoutParams.wrap({
    double weight = -1,
    Gravity gravity = Gravity.leftTop,
    this.offset = Offset.zero,
    double leftMargin = 0,
    double topMargin = 0,
    double rightMargin = 0,
    double bottomMargin = 0,
    double leftPadding = 0,
    double topPadding = 0,
    double rightPadding = 0,
    double bottomPadding = 0,
  }) : super.wrapAll(
         weight: weight,
         gravity: gravity,
         leftMargin: leftMargin,
         topMargin: topMargin,
         rightMargin: rightMargin,
         bottomMargin: bottomMargin,
         leftPadding: leftPadding,
         topPadding: topPadding,
         rightPadding: rightPadding,
         bottomPadding: bottomPadding,
       );
}

class FrameLayout extends ViewGroupNode {
  bool measureAllChildren = false;

  FrameLayout(super.context, {EdgeInsets padding = EdgeInsets.zero}) {
    if (padding != EdgeInsets.zero) {
      layoutParams = LayoutParams.matchAll(
        leftPadding: padding.left,
        topPadding: padding.top,
        rightPadding: padding.right,
        bottomPadding: padding.bottom,
      );
    }
  }

  bool getMeasureAllChildren() => measureAllChildren;

  void setMeasureAllChildren(bool measureAll) {
    if (measureAllChildren == measureAll) {
      return;
    }
    measureAllChildren = measureAll;
    requestLayout(LayoutReason.other);
  }

  @override
  LayoutParams generateLayoutParams(LayoutParams layoutParams) {
    if (layoutParams is FrameLayoutParams) {
      return layoutParams;
    }
    return FrameLayoutParams(
      width: layoutParams.width,
      height: layoutParams.height,
      weight: layoutParams.weight,
      gravity: layoutParams.gravity,
      leftMargin: _sanitizeMargin(layoutParams.leftMargin),
      topMargin: _sanitizeMargin(layoutParams.topMargin),
      rightMargin: _sanitizeMargin(layoutParams.rightMargin),
      bottomMargin: _sanitizeMargin(layoutParams.bottomMargin),
      leftPadding: layoutParams.leftPadding,
      topPadding: layoutParams.topPadding,
      rightPadding: layoutParams.rightPadding,
      bottomPadding: layoutParams.bottomPadding,
    );
  }

  static double _sanitizeMargin(double value) => value.isFinite ? value : 0.0;

  @override
  Size onMeasure(
    LayoutReason reason,
    MeasureSpec widthSpec,
    MeasureSpec heightSpec,
  ) {
    final widthNotExact = !widthSpec.mode.isExactly;
    final heightNotExact = !heightSpec.mode.isExactly;
    List<ViewNode>? matchParentChildren;
    var maxWidth = 0.0;
    var maxHeight = 0.0;

    for (final child in layoutChildren) {
      _measureChildWithMargins(reason, child, widthSpec, 0, heightSpec, 0);
      final lp = child.layoutParams;
      maxWidth = math.max(maxWidth, child.width + lp.hMargin);
      maxHeight = math.max(maxHeight, child.height + lp.vMargin);
      if ((widthNotExact && lp.width.isMatch) ||
          (heightNotExact && lp.height.isMatch)) {
        (matchParentChildren ??= <ViewNode>[]).add(child);
      }
    }

    final horizontalPadding = layoutParams.hPadding;
    final verticalPadding = layoutParams.vPadding;
    final measuredWidth = resolveSize(maxWidth + horizontalPadding, widthSpec);
    final measuredHeight = resolveSize(
      maxHeight + verticalPadding,
      heightSpec,
    );

    if (matchParentChildren != null && matchParentChildren.isNotEmpty) {
      for (final child in matchParentChildren) {
        final lp = child.layoutParams;
        final childWidthSpec = lp.width.isMatch
            ? MeasureSpec.exactly(
                math.max(0.0, measuredWidth - horizontalPadding - lp.hMargin),
              )
            : _childMeasureSpec(
                widthSpec,
                horizontalPadding + lp.hMargin,
                lp.width,
              );
        final childHeightSpec = lp.height.isMatch
            ? MeasureSpec.exactly(
                math.max(0.0, measuredHeight - verticalPadding - lp.vMargin),
              )
            : _childMeasureSpec(
                heightSpec,
                verticalPadding + lp.vMargin,
                lp.height,
              );

        child.measure(reason, childWidthSpec, childHeightSpec);
      }
    }

    return Size(measuredWidth, measuredHeight);
  }

  void _measureChildWithMargins(
    LayoutReason reason,
    ViewNode child,
    MeasureSpec parentWidthSpec,
    double widthUsed,
    MeasureSpec parentHeightSpec,
    double heightUsed,
  ) {
    final lp = child.layoutParams;
    final childWidthSpec = _childMeasureSpec(
      parentWidthSpec,
      layoutParams.hPadding + lp.hMargin + widthUsed,
      lp.width,
    );
    final childHeightSpec = _childMeasureSpec(
      parentHeightSpec,
      layoutParams.vPadding + lp.vMargin + heightUsed,
      lp.height,
    );
    child.measure(reason, childWidthSpec, childHeightSpec);
  }

  MeasureSpec _childMeasureSpec(
    MeasureSpec spec,
    double padding,
    SizeParams childDimension,
  ) {
    final size = math.max(0.0, spec.size - padding);
    if (spec.mode.isExactly) {
      if (childDimension.isExactly) {
        return MeasureSpec.exactly(childDimension.convert(size));
      }
      if (childDimension.isMatch) {
        return MeasureSpec.exactly(size);
      }
      return MeasureSpec.atMost(size);
    }
    if (spec.mode.isAtMost) {
      if (childDimension.isExactly) {
        return MeasureSpec.exactly(childDimension.convert(size));
      }
      return MeasureSpec.atMost(size);
    }
    if (childDimension.isExactly) {
      return MeasureSpec.exactly(childDimension.convert(size));
    }
    return MeasureSpec.unLimit(useZeroWhenMeasureSpecModeIsUnLimit ? 0 : size);
  }

  @override
  void onLayout(LayoutReason reason, bool changed, Rect bounds) {
    final parentLeft = layoutParams.leftPadding;
    final parentRight = width - layoutParams.rightPadding;
    final parentTop = layoutParams.topPadding;
    final parentBottom = height - layoutParams.bottomPadding;

    for (final child in layoutChildren) {
      final lp = child.layoutParams;
      final offset = lp is FrameLayoutParams ? lp.offset : Offset.zero;
      final childLeft =
          _resolveChildLeft(parentLeft, parentRight, child.width, lp) +
          (offset.dx.isFinite ? offset.dx : 0.0);

      final childTop =
          _resolveChildTop(parentTop, parentBottom, child.height, lp) +
          (offset.dy.isFinite ? offset.dy : 0.0);

      child.layout(
        reason,
        childLeft,
        childTop,
        childLeft + child.width,
        childTop + child.height,
      );
    }
  }

  double _resolveChildLeft(
    double parentLeft,
    double parentRight,
    double childWidth,
    LayoutParams lp,
  ) {
    final gravity = lp.gravity;
    if (gravity.x == 0) {
      return parentLeft +
          (parentRight - parentLeft - childWidth + lp.leftMargin - lp.rightMargin) / 2;
    }
    if (gravity.x == 1) {
      return parentRight - childWidth - lp.rightMargin;
    }
    return parentLeft + lp.leftMargin;
  }

  double _resolveChildTop(
    double parentTop,
    double parentBottom,
    double childHeight,
    LayoutParams lp,
  ) {
    final gravity = lp.gravity;
    if (gravity.y == 0) {
      return parentTop +
          (parentBottom - parentTop - childHeight + lp.topMargin - lp.bottomMargin) / 2;
    }
    if (gravity.y == 1) {
      return parentBottom - childHeight - lp.bottomMargin;
    }
    return parentTop + lp.topMargin;
  }
}
