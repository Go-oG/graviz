import 'dart:math' as math;

import 'package:graviz/graviz.dart';
import 'package:graviz/src/interaction/tooltip/tooltip_util.dart';
import 'package:material_ui/material_ui.dart' hide Tooltip;

/// 提示框定位容器，根据锚点、固定位置及边界约束（confine）计算并放置浮层子节点
class TooltipAnchor extends StatelessWidget {
  final TooltipMenu menu;
  final Offset anchorOffset;
  final Offset? position;
  final Widget child;

  const TooltipAnchor({
    super.key,
    required this.menu,
    this.anchorOffset = Offset.zero,
    this.position,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: CustomSingleChildLayout(
        delegate: _TooltipPositionDelegate(menu: menu, anchorOffset: anchorOffset, position: position),
        child: child,
      ),
    );
  }

  static Offset resolvePosition({
    required TooltipMenu menu,
    required Offset anchorOffset,
    required Size parentSize,
    required Size childSize,
  }) {
    return _resolveTooltipPosition(
      menu: menu,
      anchorOffset: anchorOffset,
      parentSize: parentSize,
      childSize: childSize,
    );
  }

  static BoxConstraints resolveChildConstraints({required TooltipMenu menu, required BoxConstraints constraints}) {
    return _TooltipPositionDelegate(
      menu: menu,
      anchorOffset: Offset.zero,
      position: null,
    ).getConstraintsForChild(constraints);
  }
}

/// 负责约束提示框尺寸并解析其相对父容器偏移量的单子节点布局代理
class _TooltipPositionDelegate extends SingleChildLayoutDelegate {
  final TooltipMenu menu;
  final Offset anchorOffset;
  final Offset? position;

  const _TooltipPositionDelegate({required this.menu, required this.anchorOffset, required this.position});

  Tooltip get tooltip => menu.toolTip;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final EdgeInsets margin = tooltip.boundaryMargin;
    final widthBounds = TooltipUtil.sanitizeWidthBounds(
      tooltip,
      availableWidth: constraints.maxWidth,
      horizontalInset: margin.horizontal,
    );
    final maxAllowedHeight = math.max(0.0, constraints.maxHeight - margin.vertical);
    final maxHeight = _sanitizeMax(tooltip.maxHeight, maxAllowedHeight);

    return BoxConstraints(
      minWidth: widthBounds.minWidth,
      minHeight: 0,
      maxWidth: widthBounds.maxWidth,
      maxHeight: maxHeight,
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final resolved = position;
    if (resolved != null) {
      return _applyConfine(tooltip, parentSize: size, childSize: childSize, raw: resolved);
    }
    return _resolveTooltipPosition(menu: menu, anchorOffset: anchorOffset, parentSize: size, childSize: childSize);
  }

  double _sanitizeMax(double? value, double fallback) {
    if (value == null || !value.isFinite || value <= 0) {
      return fallback;
    }
    return math.min(value, fallback);
  }

  @override
  bool shouldRelayout(covariant _TooltipPositionDelegate oldDelegate) {
    return menu != oldDelegate.menu || anchorOffset != oldDelegate.anchorOffset || position != oldDelegate.position;
  }
}

Offset _resolveTooltipPosition({
  required TooltipMenu menu,
  required Offset anchorOffset,
  required Size parentSize,
  required Size childSize,
}) {
  final tooltip = menu.toolTip;
  final anchor = _resolveAnchor(menu, anchorOffset, parentSize);
  final gap = tooltip.gap;
  final fixed = tooltip.fixPosition;
  final raw = fixed != null && fixed.length >= 2
      ? anchor
      : _resolveFollowAnchorPosition(
          tooltip: tooltip,
          anchor: anchor,
          parentSize: parentSize,
          childSize: childSize,
          gap: gap,
        );

  return _applyConfine(tooltip, parentSize: parentSize, childSize: childSize, raw: raw);
}

Offset _resolveAnchor(TooltipMenu menu, Offset anchorOffset, Size parentSize) {
  final fixed = menu.toolTip.fixPosition;
  if (fixed != null && fixed.length >= 2) {
    final double dx = fixed[0].resolve(parentSize.width);
    final double dy = fixed[1].resolve(parentSize.height);
    return Offset(dx, dy);
  }
  return menu.anchor + anchorOffset;
}

Offset _resolveFollowAnchorPosition({
  required Tooltip tooltip,
  required Offset anchor,
  required Size parentSize,
  required Size childSize,
  required Offset gap,
}) {
  final margin = tooltip.boundaryMargin;
  final rightCandidate = anchor.dx + gap.dx;
  final leftCandidate = anchor.dx - gap.dx - childSize.width;
  final bottomCandidate = anchor.dy + gap.dy;
  final topCandidate = anchor.dy - gap.dy - childSize.height;

  if (!tooltip.confine) {
    return Offset(rightCandidate, bottomCandidate);
  }

  final maxRight = parentSize.width - margin.right;
  final maxBottom = parentSize.height - margin.bottom;
  final canPlaceRight = rightCandidate + childSize.width <= maxRight;
  final canPlaceLeft = leftCandidate >= margin.left;
  final canPlaceBottom = bottomCandidate + childSize.height <= maxBottom;
  final canPlaceTop = topCandidate >= margin.top;

  final leftSpace = anchor.dx - margin.left;
  final rightSpace = maxRight - anchor.dx;
  final topSpace = anchor.dy - margin.top;
  final bottomSpace = maxBottom - anchor.dy;

  final dx = canPlaceRight || (!canPlaceLeft && rightSpace >= leftSpace) ? rightCandidate : leftCandidate;
  final dy = canPlaceBottom || (!canPlaceTop && bottomSpace >= topSpace) ? bottomCandidate : topCandidate;
  return Offset(dx, dy);
}

Offset _applyConfine(Tooltip tooltip, {required Size parentSize, required Size childSize, required Offset raw}) {
  if (!tooltip.confine) {
    return _finiteOffset(raw, tooltip.boundaryMargin.topLeft);
  }
  final safe = _finiteOffset(raw, tooltip.boundaryMargin.topLeft);
  return InteractionUtil.clampOffsetToSize(
    safe,
    parentSize: parentSize,
    childSize: childSize,
    margin: tooltip.boundaryMargin,
  );
}

Offset _finiteOffset(Offset offset, Offset fallback) => Offset(
  offset.dx.isFinite ? offset.dx : (fallback.dx.isFinite ? fallback.dx : 0),
  offset.dy.isFinite ? offset.dy : (fallback.dy.isFinite ? fallback.dy : 0),
);
