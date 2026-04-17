import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart' show Axis, VerticalDirection, WrapAlignment, WrapCrossAlignment;
import 'package:graviz/graviz.dart';

class WrapLayout extends ViewGroupNode {
  Axis _direction = Axis.horizontal;
  WrapAlignment _alignment = WrapAlignment.start;
  double _spacing = 0;

  WrapAlignment _runAlignment = WrapAlignment.start;
  double _runSpacing = 0;
  WrapCrossAlignment _crossAxisAlignment = WrapCrossAlignment.start;

  VerticalDirection _verticalDirection = VerticalDirection.down;
  List<_RunMetrics> _runMetrics = const [];
  _AxisSize _childrenAxisSize = _AxisSize.empty;

  WrapLayout(super.context);

  Axis get direction => _direction;

  set direction(Axis value) {
    if (_direction == value) {
      return;
    }
    _direction = value;
    requestLayout(LayoutReason.other);
  }

  WrapAlignment get alignment => _alignment;

  set alignment(WrapAlignment value) {
    if (_alignment == value) {
      return;
    }
    _alignment = value;
    requestLayout(LayoutReason.other);
  }

  double get spacing => _spacing;

  set spacing(double value) {
    final safe = value.isFinite && value >= 0 ? value : 0.0;
    if (_spacing == safe) {
      return;
    }
    _spacing = safe;
    requestLayout(LayoutReason.other);
  }

  WrapAlignment get runAlignment => _runAlignment;

  set runAlignment(WrapAlignment value) {
    if (_runAlignment == value) {
      return;
    }
    _runAlignment = value;
    requestLayout(LayoutReason.other);
  }

  double get runSpacing => _runSpacing;

  set runSpacing(double value) {
    final safe = value.isFinite && value >= 0 ? value : 0.0;
    if (_runSpacing == safe) {
      return;
    }
    _runSpacing = safe;
    requestLayout(LayoutReason.other);
  }

  WrapCrossAlignment get crossAxisAlignment => _crossAxisAlignment;

  set crossAxisAlignment(WrapCrossAlignment value) {
    if (_crossAxisAlignment == value) {
      return;
    }
    _crossAxisAlignment = value;
    requestLayout(LayoutReason.other);
  }

  VerticalDirection get verticalDirection => _verticalDirection;

  set verticalDirection(VerticalDirection value) {
    if (_verticalDirection == value) {
      return;
    }
    _verticalDirection = value;
    requestLayout(LayoutReason.other);
  }

  void _clearRunCache() {
    _runMetrics = const [];
    _childrenAxisSize = _AxisSize.empty;
  }

  @override
  void removeView(ViewNode view, {bool relayout = true}) {
    _clearRunCache();
    super.removeView(view, relayout: relayout);
  }

  @override
  void removeAllViews({bool relayout = true}) {
    _clearRunCache();
    super.removeAllViews(relayout: relayout);
  }

  @override
  void clearChildren() {
    _clearRunCache();
    super.clearChildren();
  }

  @override
  void onChildZIndexChanged(ViewNode child, int oldZIndex, int newZIndex) {
    _clearRunCache();
    super.onChildZIndexChanged(child, oldZIndex, newZIndex);
    requestLayout(LayoutReason.other);
  }

  @override
  void dispose() {
    _clearRunCache();
    super.dispose();
  }

  @override
  Size onMeasure(LayoutReason reason, MeasureSpec widthSpec, MeasureSpec heightSpec) {
    if (layoutChildren.isEmpty) {
      _clearRunCache();
      return Size(resolveSize(layoutParams.hPadding, widthSpec), resolveSize(layoutParams.vPadding, heightSpec));
    }

    final widthSpecSansPadding = _adjust(widthSpec, -layoutParams.hPadding);
    final heightSpecSansPadding = _adjust(heightSpec, -layoutParams.vPadding);
    final result = _computeRuns(reason, widthSpecSansPadding, heightSpecSansPadding);
    _childrenAxisSize = result.childrenAxisSize;
    _runMetrics = result.runMetrics;

    final measuredContent = _childrenAxisSize
        .applyMeasureSpecs(widthSpecSansPadding, heightSpecSansPadding, _direction)
        .toSize(_direction);
    return Size(
      resolveSize(measuredContent.width + layoutParams.hPadding, widthSpec),
      resolveSize(measuredContent.height + layoutParams.vPadding, heightSpec),
    );
  }

  @override
  void onLayout(LayoutReason reason, bool changed, Rect bounds) {
    if (_runMetrics.isEmpty) {
      return;
    }
    final contentWidth = math.max(0.0, width - layoutParams.hPadding);
    final contentHeight = math.max(0.0, height - layoutParams.vPadding);
    final containerAxisSize = _AxisSize.fromSize(size: Size(contentWidth, contentHeight), direction: _direction);
    final freeAxisSize = containerAxisSize - _childrenAxisSize;
    _positionChildren(reason, freeAxisSize, containerAxisSize);
  }

  _ComputeRunsResult _computeRuns(LayoutReason reason, MeasureSpec widthSpec, MeasureSpec heightSpec) {
    final looseWidthSpec = widthSpec.mode.isExactly ? MeasureSpec.atMost(widthSpec.size) : widthSpec;
    final looseHeightSpec = heightSpec.mode.isExactly ? MeasureSpec.atMost(heightSpec.size) : heightSpec;
    final childWidthSpec = _direction == Axis.horizontal ? looseWidthSpec : MeasureSpec.unLimit(widthSpec.size);
    final childHeightSpec = _direction == Axis.horizontal ? MeasureSpec.unLimit(heightSpec.size) : looseHeightSpec;
    final mainAxisSpec = _direction == Axis.horizontal ? widthSpec : heightSpec;
    final mainAxisLimit = mainAxisSpec.mode.isUnLimit ? double.infinity : mainAxisSpec.size;
    final runMetrics = <_RunMetrics>[];

    _RunMetrics? currentRun;
    var childrenAxisSize = _AxisSize.empty;
    for (final child in layoutChildren) {
      _measureChildWithMargins(reason, child, childWidthSpec, childHeightSpec);
      final childSize = _AxisSize.fromSize(size: _childMarginSize(child), direction: _direction);
      final newRun = currentRun == null
          ? _RunMetrics(child, childSize)
          : currentRun.tryAddingNewChild(child, childSize, _spacing, mainAxisLimit);
      if (newRun != null) {
        runMetrics.add(newRun);
        childrenAxisSize += currentRun?.axisSize.flipped ?? _AxisSize.empty;
        currentRun = newRun;
      }
    }

    final totalRunSpacing = _runSpacing * (runMetrics.length - 1);
    childrenAxisSize += _AxisSize(mainAxisExtent: totalRunSpacing, crossAxisExtent: 0) + currentRun!.axisSize.flipped;
    return _ComputeRunsResult(childrenAxisSize.flipped, runMetrics);
  }

  void _positionChildren(LayoutReason reason, _AxisSize freeAxisSize, _AxisSize containerAxisSize) {
    final crossAxisFreeSpace = math.max(0.0, freeAxisSize.crossAxisExtent);
    final (flipMainAxis, flipCrossAxis) = _areAxesFlipped;
    final effectiveCrossAlignment = flipCrossAxis ? _crossAxisAlignment.flipped : _crossAxisAlignment;
    final (runLeadingSpace, runBetweenSpace) = _runAlignment.distributeSpace(
      crossAxisFreeSpace,
      _runSpacing,
      _runMetrics.length,
      flipCrossAxis,
    );
    final runs = flipCrossAxis ? _runMetrics.reversed : _runMetrics;

    var runCrossAxisOffset = runLeadingSpace;
    for (final run in runs) {
      final runCrossAxisExtent = run.axisSize.crossAxisExtent;
      final mainAxisFreeSpace = math.max(0.0, containerAxisSize.mainAxisExtent - run.axisSize.mainAxisExtent);
      final (childLeadingSpace, childBetweenSpace) = _alignment.distributeSpace(
        mainAxisFreeSpace,
        _spacing,
        run.childCount,
        flipMainAxis,
      );

      var childMainAxisOffset = childLeadingSpace;
      final runChildren = flipMainAxis ? run._children.reversed : run._children;
      for (final child in runChildren) {
        final lp = child.layoutParams;
        final childAxisSize = _AxisSize.fromSize(size: _childMarginSize(child), direction: _direction);
        final childCrossAxisOffset =
            effectiveCrossAlignment.alignment * (runCrossAxisExtent - childAxisSize.crossAxisExtent);
        final marginMainStart = _direction == Axis.horizontal ? lp.leftMargin : lp.topMargin;
        final marginCrossStart = _direction == Axis.horizontal ? lp.topMargin : lp.leftMargin;
        final offset = _getOffset(
          childMainAxisOffset + marginMainStart,
          runCrossAxisOffset + childCrossAxisOffset + marginCrossStart,
        );
        final childLeft = layoutParams.leftPadding + offset.dx;
        final childTop = layoutParams.topPadding + offset.dy;
        child.layout(reason, childLeft, childTop, childLeft + child.width, childTop + child.height);
        childMainAxisOffset += childAxisSize.mainAxisExtent + childBetweenSpace;
      }
      runCrossAxisOffset += runCrossAxisExtent + runBetweenSpace;
    }
  }

  (bool flipMainAxis, bool flipCrossAxis) get _areAxesFlipped {
    const flipHorizontal = false;
    final flipVertical = switch (_verticalDirection) {
      VerticalDirection.down => false,
      VerticalDirection.up => true,
    };
    return switch (_direction) {
      Axis.horizontal => (flipHorizontal, flipVertical),
      Axis.vertical => (flipVertical, flipHorizontal),
    };
  }

  Size _childMarginSize(ViewNode child) {
    final lp = child.layoutParams;
    return Size(child.width + lp.hMargin, child.height + lp.vMargin);
  }

  Offset _getOffset(double mainAxisOffset, double crossAxisOffset) {
    return switch (_direction) {
      Axis.horizontal => Offset(mainAxisOffset, crossAxisOffset),
      Axis.vertical => Offset(crossAxisOffset, mainAxisOffset),
    };
  }

  void _measureChildWithMargins(LayoutReason reason, ViewNode child, MeasureSpec widthSpec, MeasureSpec heightSpec) {
    final lp = child.layoutParams;
    final childWidthSpec = _childMeasureSpec(widthSpec, lp.hMargin, lp.width);
    final childHeightSpec = _childMeasureSpec(heightSpec, lp.vMargin, lp.height);
    child.measure(reason, childWidthSpec, childHeightSpec);
  }

  MeasureSpec _childMeasureSpec(MeasureSpec spec, double padding, SizeParams childDimension) {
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

  MeasureSpec _adjust(MeasureSpec spec, double delta) {
    final size = math.max(0.0, spec.size + delta);
    if (spec.mode.isExactly) {
      return MeasureSpec.exactly(size);
    }
    if (spec.mode.isAtMost) {
      return MeasureSpec.atMost(size);
    }
    return MeasureSpec.unLimit(size);
  }
}

final class _ComputeRunsResult {
  final _AxisSize childrenAxisSize;
  final List<_RunMetrics> runMetrics;

  const _ComputeRunsResult(this.childrenAxisSize, this.runMetrics);
}

final class _RunMetrics {
  _RunMetrics(ViewNode leadingChild, this.axisSize) : _children = [leadingChild];

  _AxisSize axisSize;

  final List<ViewNode> _children;

  int get childCount => _children.length;

  _RunMetrics? tryAddingNewChild(
    ViewNode child,
    _AxisSize childSize,
    double spacing,
    double maxMainExtent,
  ) {
    final needsNewRun =
        axisSize.mainAxisExtent + childSize.mainAxisExtent + spacing - maxMainExtent > precisionErrorTolerance;
    if (needsNewRun) {
      return _RunMetrics(child, childSize);
    }
    axisSize += childSize + _AxisSize(mainAxisExtent: spacing, crossAxisExtent: 0);
    _children.add(child);
    return null;
  }

  Iterable<ViewNode> get children {
    return _children;
  }
}

final class _AxisSize {
  static const empty = _AxisSize(mainAxisExtent: 0, crossAxisExtent: 0);

  final double mainAxisExtent;
  final double crossAxisExtent;

  const _AxisSize({required this.mainAxisExtent, required this.crossAxisExtent});

  factory _AxisSize.fromSize({required Size size, required Axis direction}) {
    return switch (direction) {
      Axis.horizontal => _AxisSize(mainAxisExtent: size.width, crossAxisExtent: size.height),
      Axis.vertical => _AxisSize(mainAxisExtent: size.height, crossAxisExtent: size.width),
    };
  }

  Size toSize(Axis direction) {
    return switch (direction) {
      Axis.horizontal => Size(mainAxisExtent, crossAxisExtent),
      Axis.vertical => Size(crossAxisExtent, mainAxisExtent),
    };
  }

  _AxisSize applyMeasureSpecs(MeasureSpec widthSpec, MeasureSpec heightSpec, Axis direction) {
    final size = toSize(direction);
    return _AxisSize.fromSize(
      size: Size(_resolveSpec(size.width, widthSpec), _resolveSpec(size.height, heightSpec)),
      direction: direction,
    );
  }

  _AxisSize get flipped {
    return _AxisSize(mainAxisExtent: crossAxisExtent, crossAxisExtent: mainAxisExtent);
  }

  _AxisSize operator +(_AxisSize other) {
    return _AxisSize(
      mainAxisExtent: mainAxisExtent + other.mainAxisExtent,
      crossAxisExtent: math.max(crossAxisExtent, other.crossAxisExtent),
    );
  }

  _AxisSize operator -(_AxisSize other) {
    return _AxisSize(
      mainAxisExtent: mainAxisExtent - other.mainAxisExtent,
      crossAxisExtent: crossAxisExtent - other.crossAxisExtent,
    );
  }

  static double _resolveSpec(double desiredSize, MeasureSpec spec) {
    if (spec.mode.isExactly) {
      return spec.size;
    }
    if (spec.mode.isAtMost) {
      return math.min(desiredSize, spec.size);
    }
    return desiredSize;
  }
}

extension on WrapAlignment {
  (double leadingSpace, double betweenSpace) distributeSpace(
    double freeSpace,
    double itemSpacing,
    int itemCount,
    bool flipped,
  ) {
    assert(itemCount > 0);
    return switch (this) {
      WrapAlignment.start => (flipped ? freeSpace : 0.0, itemSpacing),
      WrapAlignment.end => WrapAlignment.start.distributeSpace(freeSpace, itemSpacing, itemCount, !flipped),
      WrapAlignment.spaceBetween when itemCount < 2 => WrapAlignment.start.distributeSpace(
        freeSpace,
        itemSpacing,
        itemCount,
        flipped,
      ),
      WrapAlignment.center => (freeSpace / 2.0, itemSpacing),
      WrapAlignment.spaceBetween => (0, freeSpace / (itemCount - 1) + itemSpacing),
      WrapAlignment.spaceAround => (freeSpace / itemCount / 2, freeSpace / itemCount + itemSpacing),
      WrapAlignment.spaceEvenly => (freeSpace / (itemCount + 1), freeSpace / (itemCount + 1) + itemSpacing),
    };
  }
}

extension on WrapCrossAlignment {
  WrapCrossAlignment get flipped {
    return switch (this) {
      WrapCrossAlignment.start => WrapCrossAlignment.end,
      WrapCrossAlignment.end => WrapCrossAlignment.start,
      WrapCrossAlignment.center => WrapCrossAlignment.center,
    };
  }

  double get alignment {
    return switch (this) {
      WrapCrossAlignment.start => 0,
      WrapCrossAlignment.end => 1,
      WrapCrossAlignment.center => 0.5,
    };
  }
}
