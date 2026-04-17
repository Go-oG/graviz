import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// 横向按子项内容收缩并限制宽度的垂直布局（单趟测量，无需 IntrinsicWidth）
class WrapColumn extends StatelessWidget {
  const WrapColumn({
    super.key,
    this.minWidth = 0,
    this.maxWidth,
    this.mainAxisAlignment = MainAxisAlignment.start,
    this.mainAxisSize = MainAxisSize.min,
    this.crossAxisAlignment = CrossAxisAlignment.center,
    this.textDirection,
    this.verticalDirection = VerticalDirection.down,
    this.textBaseline,
    this.spacing = 0,
    this.children = const <Widget>[],
  }) : assert(minWidth >= 0 && minWidth < double.infinity),
       assert(maxWidth == null || maxWidth >= minWidth);

  final double minWidth;
  final double? maxWidth;
  final MainAxisAlignment mainAxisAlignment;
  final MainAxisSize mainAxisSize;
  final CrossAxisAlignment crossAxisAlignment;
  final TextDirection? textDirection;
  final VerticalDirection verticalDirection;
  final TextBaseline? textBaseline;
  final double spacing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final resolvedDirection = textDirection ?? Directionality.maybeOf(context) ?? TextDirection.ltr;
    return _WrapColumnRenderWidget(
      minWidth: minWidth,
      maxWidth: maxWidth,
      mainAxisAlignment: mainAxisAlignment,
      mainAxisSize: mainAxisSize,
      crossAxisAlignment: crossAxisAlignment,
      textDirection: resolvedDirection,
      verticalDirection: verticalDirection,
      spacing: spacing,
      children: [for (final child in children) _wrapFlexChild(child)],
    );
  }

  Widget _wrapFlexChild(Widget child) {
    if (child is Flexible) {
      return _WrapColumnFlex(key: child.key, flex: child.flex, fit: child.fit, child: child.child);
    }
    if (child is Spacer) {
      return _WrapColumnFlex(key: child.key, flex: child.flex, fit: FlexFit.tight, child: const SizedBox.shrink());
    }
    return child;
  }
}

final class _WrapColumnParentData extends ContainerBoxParentData<RenderBox> {
  int flex = 0;
  FlexFit fit = FlexFit.loose;
}

final class _WrapColumnFlex extends ParentDataWidget<_WrapColumnParentData> {
  final int flex;
  final FlexFit fit;

  const _WrapColumnFlex({super.key, required this.flex, required this.fit, required super.child});

  @override
  void applyParentData(RenderObject renderObject) {
    final parentData = renderObject.parentData! as _WrapColumnParentData;
    var needsLayout = false;
    if (parentData.flex != flex) {
      parentData.flex = flex;
      needsLayout = true;
    }
    if (parentData.fit != fit) {
      parentData.fit = fit;
      needsLayout = true;
    }
    if (needsLayout) {
      renderObject.parent?.markNeedsLayout();
    }
  }

  @override
  Type get debugTypicalAncestorWidgetClass => WrapColumn;
}

final class _WrapColumnRenderWidget extends MultiChildRenderObjectWidget {
  final double minWidth;
  final double? maxWidth;
  final MainAxisAlignment mainAxisAlignment;
  final MainAxisSize mainAxisSize;
  final CrossAxisAlignment crossAxisAlignment;
  final TextDirection textDirection;
  final VerticalDirection verticalDirection;
  final double spacing;

  const _WrapColumnRenderWidget({
    required this.minWidth,
    required this.maxWidth,
    required this.mainAxisAlignment,
    required this.mainAxisSize,
    required this.crossAxisAlignment,
    required this.textDirection,
    required this.verticalDirection,
    required this.spacing,
    required super.children,
  });

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderWrapColumn(
      minWidth: minWidth,
      maxWidth: maxWidth,
      mainAxisAlignment: mainAxisAlignment,
      mainAxisSize: mainAxisSize,
      crossAxisAlignment: crossAxisAlignment,
      textDirection: textDirection,
      verticalDirection: verticalDirection,
      spacing: spacing,
    );
  }

  @override
  void updateRenderObject(BuildContext context, covariant _RenderWrapColumn renderObject) {
    renderObject
      ..minWidth = minWidth
      ..maxWidth = maxWidth
      ..mainAxisAlignment = mainAxisAlignment
      ..mainAxisSize = mainAxisSize
      ..crossAxisAlignment = crossAxisAlignment
      ..textDirection = textDirection
      ..verticalDirection = verticalDirection
      ..spacing = spacing;
  }
}

final class _RenderWrapColumn extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _WrapColumnParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _WrapColumnParentData> {
  _RenderWrapColumn({
    required double minWidth,
    required double? maxWidth,
    required MainAxisAlignment mainAxisAlignment,
    required MainAxisSize mainAxisSize,
    required CrossAxisAlignment crossAxisAlignment,
    required TextDirection textDirection,
    required VerticalDirection verticalDirection,
    required double spacing,
  }) : _minWidth = minWidth,
       _maxWidth = maxWidth,
       _mainAxisAlignment = mainAxisAlignment,
       _mainAxisSize = mainAxisSize,
       _crossAxisAlignment = crossAxisAlignment,
       _textDirection = textDirection,
       _verticalDirection = verticalDirection,
       _spacing = spacing;

  double _minWidth;
  set minWidth(double value) {
    if (_minWidth == value) return;
    _minWidth = value;
    markNeedsLayout();
  }

  double? _maxWidth;
  set maxWidth(double? value) {
    if (_maxWidth == value) return;
    _maxWidth = value;
    markNeedsLayout();
  }

  MainAxisAlignment _mainAxisAlignment;
  set mainAxisAlignment(MainAxisAlignment value) {
    if (_mainAxisAlignment == value) return;
    _mainAxisAlignment = value;
    markNeedsLayout();
  }

  MainAxisSize _mainAxisSize;
  set mainAxisSize(MainAxisSize value) {
    if (_mainAxisSize == value) return;
    _mainAxisSize = value;
    markNeedsLayout();
  }

  CrossAxisAlignment _crossAxisAlignment;
  set crossAxisAlignment(CrossAxisAlignment value) {
    if (_crossAxisAlignment == value) return;
    _crossAxisAlignment = value;
    markNeedsLayout();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsLayout();
  }

  VerticalDirection _verticalDirection;
  set verticalDirection(VerticalDirection value) {
    if (_verticalDirection == value) return;
    _verticalDirection = value;
    markNeedsLayout();
  }

  double _spacing;
  set spacing(double value) {
    if (_spacing == value) return;
    _spacing = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _WrapColumnParentData) {
      child.parentData = _WrapColumnParentData();
    }
  }

  (double minW, double maxW) _resolvedWidthBounds(BoxConstraints constraints) {
    final targetMax = _maxWidth ?? double.infinity;
    final maxW = math.min(constraints.maxWidth, targetMax);
    final minW = math.min(math.max(constraints.minWidth, _minWidth), maxW);
    return (minW, maxW);
  }

  double get _safeSpacing => _spacing.isFinite && _spacing > 0 ? _spacing : 0;

  double get _totalSpacing => childCount > 1 ? _safeSpacing * (childCount - 1) : 0;

  @override
  double computeMinIntrinsicWidth(double height) => _intrinsicWidth(
    height,
    (child, extent) => child.getMinIntrinsicWidth(extent),
  );

  @override
  double computeMaxIntrinsicWidth(double height) => _intrinsicWidth(
    height,
    (child, extent) => child.getMaxIntrinsicWidth(extent),
  );

  double _intrinsicWidth(double height, double Function(RenderBox, double) measure) {
    var width = _minWidth;
    var remainingHeight = height - _totalSpacing;
    var totalFlex = 0;
    var child = firstChild;
    while (child != null) {
      final data = child.parentData! as _WrapColumnParentData;
      if (data.flex == 0) {
        final childHeight = child.getMaxIntrinsicHeight(double.infinity);
        width = math.max(width, measure(child, childHeight));
        if (height.isFinite) remainingHeight -= childHeight;
      } else {
        totalFlex += data.flex;
      }
      child = data.nextSibling;
    }

    if (totalFlex > 0) {
      final heightPerFlex = math.max(0.0, remainingHeight) / totalFlex;
      child = firstChild;
      while (child != null) {
        final data = child.parentData! as _WrapColumnParentData;
        if (data.flex > 0) {
          width = math.max(width, measure(child, heightPerFlex * data.flex));
        }
        child = data.nextSibling;
      }
    }
    return math.min(width, _maxWidth ?? double.infinity);
  }

  @override
  double computeMinIntrinsicHeight(double width) => _intrinsicHeight(
    width,
    (child, extent) => child.getMinIntrinsicHeight(extent),
  );

  @override
  double computeMaxIntrinsicHeight(double width) => _intrinsicHeight(
    width,
    (child, extent) => child.getMaxIntrinsicHeight(extent),
  );

  double _intrinsicHeight(double width, double Function(RenderBox, double) measure) {
    final childWidth = math.min(width, _maxWidth ?? double.infinity);
    var height = _totalSpacing;
    var totalFlex = 0;
    var heightPerFlex = 0.0;
    var child = firstChild;
    while (child != null) {
      final data = child.parentData! as _WrapColumnParentData;
      final childHeight = measure(child, childWidth);
      if (data.flex == 0) {
        height += childHeight;
      } else {
        totalFlex += data.flex;
        heightPerFlex = math.max(heightPerFlex, childHeight / data.flex);
      }
      child = data.nextSibling;
    }
    return height + heightPerFlex * totalFlex;
  }

  @override
  void performLayout() {
    final (minW, maxW) = _resolvedWidthBounds(constraints);
    final childMaxWidth = maxW;
    final nonFlexConstraints = _crossAxisAlignment == CrossAxisAlignment.stretch && maxW.isFinite
        ? BoxConstraints.tightFor(width: maxW)
        : BoxConstraints(maxWidth: childMaxWidth);

    var totalFlex = 0;
    var allocatedHeight = _totalSpacing;
    var maxChildWidth = 0.0;

    var child = firstChild;
    while (child != null) {
      final parentData = child.parentData! as _WrapColumnParentData;
      if (parentData.flex > 0) {
        totalFlex += parentData.flex;
      } else {
        child.layout(nonFlexConstraints, parentUsesSize: true);
        allocatedHeight += child.size.height;
        if (child.size.width > maxChildWidth) {
          maxChildWidth = child.size.width;
        }
      }
      child = parentData.nextSibling;
    }

    final maxHeight = constraints.maxHeight;
    final freeSpace = maxHeight.isFinite ? math.max(0.0, maxHeight - allocatedHeight) : 0.0;
    if (totalFlex > 0) {
      final spacePerFlex = freeSpace / totalFlex;
      child = firstChild;
      while (child != null) {
        final parentData = child.parentData! as _WrapColumnParentData;
        if (parentData.flex > 0) {
          final maxChildExtent = maxHeight.isFinite ? spacePerFlex * parentData.flex : double.infinity;
          final minChildExtent = parentData.fit == FlexFit.tight && maxHeight.isFinite ? maxChildExtent : 0.0;
          final flexConstraints = _crossAxisAlignment == CrossAxisAlignment.stretch && maxW.isFinite
              ? BoxConstraints(minWidth: maxW, maxWidth: maxW, minHeight: minChildExtent, maxHeight: maxChildExtent)
              : BoxConstraints(maxWidth: childMaxWidth, minHeight: minChildExtent, maxHeight: maxChildExtent);
          child.layout(flexConstraints, parentUsesSize: true);
          allocatedHeight += child.size.height;
          if (child.size.width > maxChildWidth) {
            maxChildWidth = child.size.width;
          }
        }
        child = parentData.nextSibling;
      }
    }

    final resolvedWidth = maxChildWidth.clamp(minW, maxW).toDouble();
    final desiredHeight = _mainAxisSize == MainAxisSize.max && maxHeight.isFinite ? maxHeight : allocatedHeight;
    size = constraints.constrain(Size(resolvedWidth, desiredHeight));

    if (_crossAxisAlignment == CrossAxisAlignment.stretch && !maxW.isFinite && resolvedWidth.isFinite) {
      child = firstChild;
      while (child != null) {
        final parentData = child.parentData! as _WrapColumnParentData;
        if (child.size.width != resolvedWidth) {
          child.layout(BoxConstraints.tightFor(width: resolvedWidth, height: child.size.height), parentUsesSize: true);
        }
        child = parentData.nextSibling;
      }
    }

    _positionChildren(size.width, size.height, allocatedHeight, _safeSpacing);
  }

  void _positionChildren(double width, double height, double allocatedHeight, double spacing) {
    if (childCount == 0) return;
    final remaining = math.max(0.0, height - allocatedHeight);
    final flipMain = _verticalDirection == VerticalDirection.up;
    final (leading, between) = switch (_mainAxisAlignment) {
      MainAxisAlignment.start => (0.0, 0.0),
      MainAxisAlignment.end => (remaining, 0.0),
      MainAxisAlignment.center => (remaining / 2, 0.0),
      MainAxisAlignment.spaceBetween => (0.0, childCount > 1 ? remaining / (childCount - 1) : 0.0),
      MainAxisAlignment.spaceAround => (remaining / (childCount * 2), remaining / childCount),
      MainAxisAlignment.spaceEvenly => (remaining / (childCount + 1), remaining / (childCount + 1)),
    };

    var y = flipMain ? height - leading : leading;
    var child = firstChild;
    while (child != null) {
      final parentData = child.parentData! as _WrapColumnParentData;
      final childWidth = child.size.width;
      final childHeight = child.size.height;
      final x = switch (_crossAxisAlignment) {
        CrossAxisAlignment.start ||
        CrossAxisAlignment.stretch ||
        CrossAxisAlignment.baseline => _textDirection == TextDirection.rtl ? width - childWidth : 0.0,
        CrossAxisAlignment.end => _textDirection == TextDirection.rtl ? 0.0 : width - childWidth,
        CrossAxisAlignment.center => (width - childWidth) / 2,
      };
      if (flipMain) {
        y -= childHeight;
        parentData.offset = Offset(x, y);
        y -= spacing + between;
      } else {
        parentData.offset = Offset(x, y);
        y += childHeight + spacing + between;
      }
      child = parentData.nextSibling;
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
