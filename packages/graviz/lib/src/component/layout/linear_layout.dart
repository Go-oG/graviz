import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

class LinearLayout extends ViewGroupNode {
  LinearLayout(super.context, {EdgeInsets padding = EdgeInsets.zero}) {
    if (padding != EdgeInsets.zero) {
      layoutParams = LayoutParams.matchAll(
        leftPadding: padding.left,
        topPadding: padding.top,
        rightPadding: padding.right,
        bottomPadding: padding.bottom,
      );
    }
  }

  AxisDir _orientation = AxisDir.vertical;

  Gravity _gravity = Gravity.leftTop;

  bool _measureWithLargestChild = false;

  double _totalLength = 0;

  AxisDir get orientation => _orientation;

  set orientation(AxisDir value) {
    if (_orientation == value) {
      return;
    }
    _orientation = value;
    requestLayout(LayoutReason.other);
  }

  Gravity get gravity => _gravity;

  set gravity(Gravity value) {
    if (_gravity == value) {
      return;
    }
    _gravity = value;
    requestLayout(LayoutReason.other);
  }

  void setHorizontalGravity(int value) {
    gravity = Gravity(value, _gravity.y);
  }

  void setVerticalGravity(int value) {
    gravity = Gravity(_gravity.x, value);
  }

  bool get isMeasureWithLargestChild => _measureWithLargestChild;

  set measureWithLargestChild(bool enabled) {
    if (_measureWithLargestChild == enabled) {
      return;
    }
    _measureWithLargestChild = enabled;
    requestLayout(LayoutReason.other);
  }

  @override
  LayoutParams generateLayoutParams(LayoutParams layoutParams) {
    if (layoutParams is LinearLayoutParams) {
      return layoutParams;
    }
    return LinearLayoutParams(
      width: layoutParams.width,
      height: layoutParams.height,
      weight: layoutParams.weight,
      gravity: _convertChildGravity(layoutParams.gravity),
      leftMargin: layoutParams.leftMargin,
      topMargin: layoutParams.topMargin,
      rightMargin: layoutParams.rightMargin,
      bottomMargin: layoutParams.bottomMargin,
      leftPadding: layoutParams.leftPadding,
      topPadding: layoutParams.topPadding,
      rightPadding: layoutParams.rightPadding,
      bottomPadding: layoutParams.bottomPadding,
    );
  }

  @override
  Size onMeasure(
    LayoutReason reason,
    MeasureSpec widthSpec,
    MeasureSpec heightSpec,
  ) {
    if (_orientation == AxisDir.vertical) {
      return _measureVertical(reason, widthSpec, heightSpec);
    }
    return _measureHorizontal(reason, widthSpec, heightSpec);
  }

  Size _measureVertical(
    LayoutReason reason,
    MeasureSpec widthSpec,
    MeasureSpec heightSpec,
  ) {
    final horizontalPadding = layoutParams.hPadding;
    final verticalPadding = layoutParams.vPadding;
    final heightMode = heightSpec.mode;
    final widthMode = widthSpec.mode;

    var totalLength = 0.0;
    var maxWidth = 0.0;
    var alternativeMaxWidth = 0.0;
    var weightedMaxWidth = 0.0;
    var totalWeight = 0.0;
    var matchWidth = false;
    var allFillParent = true;
    var skippedMeasure = false;
    var consumedExcessSpace = 0.0;
    var largestChildHeight = 0.0;

    for (final child in layoutChildren) {
      final lp = child.layoutParams;
      final weight = _safeWeight(lp.weight);
      final useExcessSpace = lp.height.isZeroExactly && weight > 0;

      totalWeight += weight;
      var measuredInFirstPass = true;
      if (heightMode.isExactly && useExcessSpace) {
        totalLength = math.max(totalLength, totalLength + lp.vMargin);
        skippedMeasure = true;
        measuredInFirstPass = false;
      } else {
        final childHeightParam = useExcessSpace
            ? const SizeParams.wrap()
            : lp.height;
        final heightUsed = totalWeight == 0 ? totalLength : 0.0;
        final childHeightSpec = _childMeasureSpec(
          heightSpec,
          verticalPadding + lp.vMargin + heightUsed,
          childHeightParam,
        );
        final childWidthSpec = _childMeasureSpec(
          widthSpec,
          horizontalPadding + lp.hMargin,
          lp.width,
        );
        child.measure(reason, childWidthSpec, childHeightSpec);

        if (useExcessSpace) {
          consumedExcessSpace += child.height;
        }

        totalLength = math.max(
          totalLength,
          totalLength + child.height + lp.vMargin,
        );
        if (weight > 0) {
          largestChildHeight = math.max(largestChildHeight, child.height);
        }
      }

      final matchWidthLocally = !widthMode.isExactly && lp.width.isMatch;
      matchWidth = matchWidth || matchWidthLocally;

      final marginWidth = lp.hMargin;
      final measuredWidth =
          (measuredInFirstPass ? child.width : 0.0) + marginWidth;
      maxWidth = math.max(maxWidth, measuredWidth);
      allFillParent = allFillParent && lp.width.isMatch;

      if (weight > 0) {
        weightedMaxWidth = math.max(
          weightedMaxWidth,
          matchWidthLocally ? marginWidth : measuredWidth,
        );
      } else {
        alternativeMaxWidth = math.max(
          alternativeMaxWidth,
          matchWidthLocally ? marginWidth : measuredWidth,
        );
      }
    }

    final useLargestChild =
        _measureWithLargestChild && !heightMode.isExactly && largestChildHeight > 0;
    if (useLargestChild) {
      totalLength = 0;
      consumedExcessSpace = 0;
      for (final child in layoutChildren) {
        final lp = child.layoutParams;
        final childMain = _safeWeight(lp.weight) > 0 ? largestChildHeight : child.height;
        totalLength = math.max(totalLength, totalLength + childMain + lp.vMargin);
      }
    }

    totalLength += verticalPadding;
    var measuredHeight = resolveSize(totalLength, heightSpec);
    var remainingExcess = measuredHeight - totalLength + consumedExcessSpace;

    if (skippedMeasure || (totalWeight > 0 && (remainingExcess != 0 || consumedExcessSpace > 0 || useLargestChild))) {
      var remainingWeightSum = totalWeight;
      totalLength = 0;
      maxWidth = 0;
      alternativeMaxWidth = 0;
      allFillParent = true;

      for (final child in layoutChildren) {
        final lp = child.layoutParams;
        final weight = _safeWeight(lp.weight);
        if (weight > 0) {
          final share = remainingWeightSum > 0
              ? remainingExcess * weight / remainingWeightSum
              : 0.0;
          remainingExcess -= share;
          remainingWeightSum -= weight;

          final childHeight = _resolveWeightedChildMainSize(
            currentSize: child.hasSize ? child.height : 0.0,
            share: share,
            useOnlyShare: lp.height.isZeroExactly,
            largestChildSize: largestChildHeight,
            useLargestChild: useLargestChild,
          );
          final childHeightSpec = MeasureSpec.exactly(childHeight);
          final childWidthSpec = _childMeasureSpec(
            widthSpec,
            horizontalPadding + lp.hMargin,
            lp.width,
          );
          child.measure(reason, childWidthSpec, childHeightSpec);
        }

        final matchWidthLocally = !widthMode.isExactly && lp.width.isMatch;
        final measuredWidth = child.width + lp.hMargin;
        maxWidth = math.max(maxWidth, measuredWidth);
        alternativeMaxWidth = math.max(
          alternativeMaxWidth,
          matchWidthLocally ? lp.hMargin : measuredWidth,
        );
        allFillParent = allFillParent && lp.width.isMatch;
        totalLength = math.max(
          totalLength,
          totalLength + child.height + lp.vMargin,
        );
      }

      totalLength += verticalPadding;
      _totalLength = totalLength;
    } else {
      alternativeMaxWidth = math.max(alternativeMaxWidth, weightedMaxWidth);
      _totalLength = totalLength;
    }

    if (!allFillParent && !widthMode.isExactly) {
      maxWidth = alternativeMaxWidth;
    }

    maxWidth += horizontalPadding;
    measuredHeight = resolveSize(_totalLength, heightSpec);
    final measuredWidth = resolveSize(maxWidth, widthSpec);

    if (matchWidth) {
      _forceUniformWidth(reason, measuredWidth, heightSpec);
    }

    return Size(measuredWidth, measuredHeight);
  }

  Size _measureHorizontal(
    LayoutReason reason,
    MeasureSpec widthSpec,
    MeasureSpec heightSpec,
  ) {
    final horizontalPadding = layoutParams.hPadding;
    final verticalPadding = layoutParams.vPadding;
    final widthMode = widthSpec.mode;
    final heightMode = heightSpec.mode;

    var totalLength = 0.0;
    var maxHeight = 0.0;
    var alternativeMaxHeight = 0.0;
    var weightedMaxHeight = 0.0;
    var totalWeight = 0.0;
    var matchHeight = false;
    var allFillParent = true;
    var skippedMeasure = false;
    var consumedExcessSpace = 0.0;
    var largestChildWidth = 0.0;

    for (final child in layoutChildren) {
      final lp = child.layoutParams;
      final weight = _safeWeight(lp.weight);
      final useExcessSpace = lp.width.isZeroExactly && weight > 0;

      totalWeight += weight;
      var measuredInFirstPass = true;
      if (widthMode.isExactly && useExcessSpace) {
        totalLength += lp.hMargin;
        skippedMeasure = true;
        measuredInFirstPass = false;
      } else {
        final childWidthParam = useExcessSpace
            ? const SizeParams.wrap()
            : lp.width;
        final widthUsed = totalWeight == 0 ? totalLength : 0.0;
        final childWidthSpec = _childMeasureSpec(
          widthSpec,
          horizontalPadding + lp.hMargin + widthUsed,
          childWidthParam,
        );
        final childHeightSpec = _childMeasureSpec(
          heightSpec,
          verticalPadding + lp.vMargin,
          lp.height,
        );
        child.measure(reason, childWidthSpec, childHeightSpec);

        if (useExcessSpace) {
          consumedExcessSpace += child.width;
        }

        if (widthMode.isExactly) {
          totalLength += child.width + lp.hMargin;
        } else {
          totalLength = math.max(
            totalLength,
            totalLength + child.width + lp.hMargin,
          );
        }
        if (weight > 0) {
          largestChildWidth = math.max(largestChildWidth, child.width);
        }
      }

      final matchHeightLocally = !heightMode.isExactly && lp.height.isMatch;
      matchHeight = matchHeight || matchHeightLocally;

      final marginHeight = lp.vMargin;
      final measuredHeight =
          (measuredInFirstPass ? child.height : 0.0) + marginHeight;
      maxHeight = math.max(maxHeight, measuredHeight);
      allFillParent = allFillParent && lp.height.isMatch;

      if (weight > 0) {
        weightedMaxHeight = math.max(
          weightedMaxHeight,
          matchHeightLocally ? marginHeight : measuredHeight,
        );
      } else {
        alternativeMaxHeight = math.max(
          alternativeMaxHeight,
          matchHeightLocally ? marginHeight : measuredHeight,
        );
      }
    }

    final useLargestChild =
        _measureWithLargestChild && !widthMode.isExactly && largestChildWidth > 0;
    if (useLargestChild) {
      totalLength = 0;
      consumedExcessSpace = 0;
      for (final child in layoutChildren) {
        final lp = child.layoutParams;
        final childMain = _safeWeight(lp.weight) > 0 ? largestChildWidth : child.width;
        totalLength = math.max(totalLength, totalLength + childMain + lp.hMargin);
      }
    }

    totalLength += horizontalPadding;
    var measuredWidth = resolveSize(totalLength, widthSpec);
    var remainingExcess = measuredWidth - totalLength + consumedExcessSpace;

    if (skippedMeasure || (totalWeight > 0 && (remainingExcess != 0 || consumedExcessSpace > 0 || useLargestChild))) {
      var remainingWeightSum = totalWeight;
      totalLength = 0;
      maxHeight = 0;
      alternativeMaxHeight = 0;
      allFillParent = true;

      for (final child in layoutChildren) {
        final lp = child.layoutParams;
        final weight = _safeWeight(lp.weight);
        if (weight > 0) {
          final share = remainingWeightSum > 0
              ? remainingExcess * weight / remainingWeightSum
              : 0.0;
          remainingExcess -= share;
          remainingWeightSum -= weight;

          final childWidth = _resolveWeightedChildMainSize(
            currentSize: child.hasSize ? child.width : 0.0,
            share: share,
            useOnlyShare: lp.width.isZeroExactly,
            largestChildSize: largestChildWidth,
            useLargestChild: useLargestChild,
          );
          final childWidthSpec = MeasureSpec.exactly(childWidth);
          final childHeightSpec = _childMeasureSpec(
            heightSpec,
            verticalPadding + lp.vMargin,
            lp.height,
          );
          child.measure(reason, childWidthSpec, childHeightSpec);
        }

        final matchHeightLocally = !heightMode.isExactly && lp.height.isMatch;
        final measuredHeight = child.height + lp.vMargin;
        maxHeight = math.max(maxHeight, measuredHeight);
        alternativeMaxHeight = math.max(
          alternativeMaxHeight,
          matchHeightLocally ? lp.vMargin : measuredHeight,
        );
        allFillParent = allFillParent && lp.height.isMatch;
        if (widthMode.isExactly) {
          totalLength += child.width + lp.hMargin;
        } else {
          totalLength = math.max(
            totalLength,
            totalLength + child.width + lp.hMargin,
          );
        }
      }

      totalLength += horizontalPadding;
      _totalLength = totalLength;
    } else {
      alternativeMaxHeight = math.max(alternativeMaxHeight, weightedMaxHeight);
      _totalLength = totalLength;
    }

    if (!allFillParent && !heightMode.isExactly) {
      maxHeight = alternativeMaxHeight;
    }

    maxHeight += verticalPadding;
    measuredWidth = resolveSize(_totalLength, widthSpec);
    final measuredHeight = resolveSize(maxHeight, heightSpec);

    if (matchHeight) {
      _forceUniformHeight(reason, widthSpec, measuredHeight);
    }

    return Size(measuredWidth, measuredHeight);
  }

  @override
  void onLayout(LayoutReason reason, bool changed, Rect bounds) {
    if (_orientation == AxisDir.vertical) {
      _layoutVertical(reason);
    } else {
      _layoutHorizontal(reason);
    }
  }

  void _layoutVertical(LayoutReason reason) {
    final parentLeft = layoutParams.leftPadding;
    final parentRight = width - layoutParams.rightPadding;
    final parentTop = layoutParams.topPadding;
    final childSpace = parentRight - parentLeft;

    var childTop = switch (_gravity.y) {
      1 => parentTop + height - _totalLength,
      0 => parentTop + (height - _totalLength) / 2,
      _ => parentTop,
    };

    for (final child in layoutChildren) {
      final lp = child.layoutParams;
      final childGravity = _resolveChildGravity(lp);
      final childWidth = child.width;
      final childHeight = child.height;

      childTop += lp.topMargin;
      final childLeft = switch (childGravity.x) {
        0 =>
          parentLeft +
              (childSpace - childWidth + lp.leftMargin - lp.rightMargin) / 2,
        1 => parentRight - childWidth - lp.rightMargin,
        _ => parentLeft + lp.leftMargin,
      };

      child.layout(
        reason,
        childLeft,
        childTop,
        childLeft + childWidth,
        childTop + childHeight,
      );
      childTop += childHeight + lp.bottomMargin;
    }
  }

  void _layoutHorizontal(LayoutReason reason) {
    final parentLeft = layoutParams.leftPadding;
    final parentTop = layoutParams.topPadding;
    final parentBottom = height - layoutParams.bottomPadding;
    final childSpace = parentBottom - parentTop;

    var childLeft = switch (_gravity.x) {
      1 => parentLeft + width - _totalLength,
      0 => parentLeft + (width - _totalLength) / 2,
      _ => parentLeft,
    };

    for (final child in layoutChildren) {
      final lp = child.layoutParams;
      final childGravity = _resolveChildGravity(lp);
      final childWidth = child.width;
      final childHeight = child.height;

      childLeft += lp.leftMargin;
      final childTop = switch (childGravity.y) {
        0 =>
          parentTop +
              (childSpace - childHeight + lp.topMargin - lp.bottomMargin) / 2,
        1 => parentBottom - childHeight - lp.bottomMargin,
        _ => parentTop + lp.topMargin,
      };

      child.layout(
        reason,
        childLeft,
        childTop,
        childLeft + childWidth,
        childTop + childHeight,
      );
      childLeft += childWidth + lp.rightMargin;
    }
  }

  void _forceUniformWidth(
    LayoutReason reason,
    double measuredWidth,
    MeasureSpec heightSpec,
  ) {
    final uniformWidthSpec = MeasureSpec.exactly(math.max(0.0, measuredWidth));
    for (final child in layoutChildren) {
      final lp = child.layoutParams;
      if (lp.width.isMatch) {
        child.measure(
          reason,
          _childMeasureSpec(
            uniformWidthSpec,
            layoutParams.hPadding + lp.hMargin,
            lp.width,
          ),
          MeasureSpec.exactly(child.height),
        );
      }
    }
  }

  void _forceUniformHeight(
    LayoutReason reason,
    MeasureSpec widthSpec,
    double measuredHeight,
  ) {
    final uniformHeightSpec = MeasureSpec.exactly(
      math.max(0.0, measuredHeight),
    );
    for (final child in layoutChildren) {
      final lp = child.layoutParams;
      if (lp.height.isMatch) {
        child.measure(
          reason,
          MeasureSpec.exactly(child.width),
          _childMeasureSpec(
            uniformHeightSpec,
            layoutParams.vPadding + lp.vMargin,
            lp.height,
          ),
        );
      }
    }
  }

  double _resolveWeightedChildMainSize({
    required double currentSize,
    required double share,
    required bool useOnlyShare,
    required double largestChildSize,
    required bool useLargestChild,
  }) {
    final safeShare = share.isFinite ? share : 0.0;
    if (useLargestChild) {
      return math.max(0.0, largestChildSize + safeShare);
    }
    if (useOnlyShare) {
      return math.max(0.0, safeShare);
    }
    return math.max(0.0, currentSize + safeShare);
  }

  static double _safeWeight(double weight) =>
      weight.isFinite && weight > 0 ? weight : 0.0;

  Gravity _resolveChildGravity(LayoutParams lp) {
    if (lp is LinearLayoutParams &&
        lp.gravity == LinearLayoutParams.parentGravity) {
      return _gravity;
    }
    return lp.gravity;
  }

  Gravity _convertChildGravity(Gravity gravity) {
    if (gravity == Gravity.leftTop) {
      return LinearLayoutParams.parentGravity;
    }
    return gravity;
  }

  MeasureSpec _childMeasureSpec(
    MeasureSpec spec,
    double padding,
    SizeParams childDimension,
  ) {
    final size = math.max(0.0, spec.size - padding);

    if (spec.mode.isExactly) {
      if (childDimension.isExactly) {
        return MeasureSpec.exactly(childDimension.convert(size).toDouble());
      }
      if (childDimension.isMatch) {
        return MeasureSpec.exactly(size);
      }
      return MeasureSpec.atMost(size);
    }
    if (spec.mode.isAtMost) {
      if (childDimension.isExactly) {
        return MeasureSpec.exactly(childDimension.convert(size).toDouble());
      }
      return MeasureSpec.atMost(size);
    }
    if (childDimension.isExactly) {
      return MeasureSpec.exactly(childDimension.convert(size).toDouble());
    }
    return MeasureSpec.unLimit(useZeroWhenMeasureSpecModeIsUnLimit ? 0 : size);
  }
}

/// LinearLayout 专用布局参数，未指定子 gravity 时跟随父布局 gravity
class LinearLayoutParams extends LayoutParams {
  static const parentGravity = Gravity(-2, -2);

  LinearLayoutParams({
    SizeParams width = const SizeParams.match(),
    SizeParams height = const SizeParams.match(),
    double weight = -1,
    Gravity gravity = parentGravity,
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

  LinearLayoutParams.match({
    double weight = -1,
    Gravity gravity = parentGravity,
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

  LinearLayoutParams.wrap({
    double weight = -1,
    Gravity gravity = parentGravity,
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
