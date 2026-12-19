import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// 提示框内容区的纵向布局组件，负责按顺序排列可选标题与条目列表
class TooltipContentLayout extends MultiChildRenderObjectWidget {
  final bool hasTitle;

  TooltipContentLayout({super.key, required Widget? title, required List<Widget> items})
    : hasTitle = title != null,
      super(children: [?title, ...items]);

  @override
  RenderObject createRenderObject(BuildContext context) {
    return RenderTooltipContentLayout(hasTitle: hasTitle);
  }

  @override
  void updateRenderObject(BuildContext context, covariant RenderTooltipContentLayout renderObject) {
    renderObject.hasTitle = hasTitle;
  }
}

///按最宽子项确定内容宽度并在高度溢出时裁剪
class RenderTooltipContentLayout extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, TooltipContentParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, TooltipContentParentData> {
  RenderTooltipContentLayout({required bool hasTitle}) : _hasTitle = hasTitle;

  bool _hasTitle;

  bool get hasTitle => _hasTitle;

  set hasTitle(bool value) {
    if (_hasTitle == value) {
      return;
    }
    _hasTitle = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! TooltipContentParentData) {
      child.parentData = TooltipContentParentData();
    }
  }

  double _computeIntrinsicWidth(double height, {required bool useMax}) {
    var width = 0.0;
    var child = firstChild;
    while (child != null) {
      final childWidth = useMax ? child.getMaxIntrinsicWidth(height) : child.getMinIntrinsicWidth(height);
      width = math.max(width, childWidth);
      child = childAfter(child);
    }
    return width;
  }

  double _computeIntrinsicHeight(double width, {required bool useMax}) {
    var height = 0.0;
    var child = firstChild;
    while (child != null) {
      height += useMax ? child.getMaxIntrinsicHeight(width) : child.getMinIntrinsicHeight(width);
      child = childAfter(child);
    }
    return height;
  }

  @override
  double computeMinIntrinsicWidth(double height) {
    return _computeIntrinsicWidth(height, useMax: false);
  }

  @override
  double computeMaxIntrinsicWidth(double height) {
    return _computeIntrinsicWidth(height, useMax: true);
  }

  @override
  double computeMinIntrinsicHeight(double width) {
    return _computeIntrinsicHeight(width, useMax: false);
  }

  @override
  double computeMaxIntrinsicHeight(double width) {
    return _computeIntrinsicHeight(width, useMax: true);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final childConstraints = BoxConstraints(maxWidth: constraints.maxWidth);
    var width = 0.0;
    var height = 0.0;
    var child = firstChild;
    while (child != null) {
      final childSize = child.getDryLayout(childConstraints);
      width = math.max(width, childSize.width);
      height += childSize.height;
      child = childAfter(child);
    }
    return constraints.constrain(Size(width, height));
  }

  double _contentHeight = 0.0;

  @override
  void performLayout() {
    final childConstraints = BoxConstraints(maxWidth: constraints.maxWidth);
    var width = 0.0;
    var height = 0.0;
    var child = firstChild;
    while (child != null) {
      child.layout(childConstraints, parentUsesSize: true);
      final parentData = child.parentData! as TooltipContentParentData;
      parentData.offset = Offset(0, height);
      height += child.size.height;
      width = math.max(width, child.size.width);
      child = parentData.nextSibling;
    }
    _contentHeight = height;
    size = constraints.constrain(Size(width, height));
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    return defaultComputeDistanceToFirstActualBaseline(baseline);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_contentHeight > size.height + 1e-6) {
      context.pushClipRect(needsCompositing, offset, Offset.zero & size, defaultPaint);
      return;
    }
    defaultPaint(context, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    return defaultHitTestChildren(result, position: position);
  }
}

class TooltipContentParentData extends ContainerBoxParentData<RenderBox> {}
