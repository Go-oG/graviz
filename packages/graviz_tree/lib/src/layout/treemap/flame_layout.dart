import 'dart:async';
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import 'partition_layout.dart';

/// 火焰图/冰柱图布局
class FlameLayout<D> extends PartitionLayoutBase<D, FlameLayoutAttr> {
  FlameLayout({
    required super.valueFun,
    super.sort,
    super.isFlame = true,
    super.itemHeight,
    super.minRectWidth = 1.0,
    super.verticalPadding = 0.0,
    super.valueConflictStrategy = ValueConflictStrategy.sum,
    super.selfWeight = 0.0,
    super.align = Align.start,
    super.epsilon = 1e-9,
  }) : super(coordUsePolar: false);

  @override
  FlameLayoutAttr generateNodeAttr(TreeNode<D> node) => FlameLayoutAttr();
}

final class FlameLayoutAttr extends Rect2LayoutAttr with PartitionAttrMixin {
  FlameLayoutAttr() : super(width: 0, height: 0, shapeUseCircle: false);

  @override
  ({double left, double width}) get partitionRect => (left: left, width: width);

  @override
  void clearPartition() {
    x = 0;
    y = 0;
    width = 0;
    height = 0;
  }

  @override
  void setCartesianPartition({
    required double left,
    required double width,
    required double top,
    required double height,
  }) {
    x = left + width / 2;
    y = top + height / 2;
    this.width = width;
    this.height = height;
  }

  @override
  void setPolarPartition({
    required double innerRadius,
    required double outerRadius,
    required double maxRadius,
    required Angle startAngle,
    required Angle sweepAngle,
    required Angle padAngle,
    required double cornerRadius,
    required Offset center,
  }) {}

  @override
  FutureOr<Shape> toShape(
    view,
    element,
    shapeType,
    LineStyle lineStyle,
    List<double> dash,
  ) {
    return RectLayoutAttr.fromRect(
      Rect.fromLTRB(left, top, right, bottom),
    ).toShape(view, element, shapeType, lineStyle, dash);
  }
}
