import 'dart:math';
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

typedef SunburstDR<D> = TreeLayoutRuntime<D, SunburstAttr, NoneLayoutAttr>;

/// 旭日图布局
class SunburstTransform<D> extends PartitionLayoutBase<D, SunburstAttr> {

  SunburstTransform({
    required super.valueFun,
    super.center = const [Num.percent(0.5), Num.percent(0.5)],
    super.radius = const [Num.percent(0.15), Num.percent(0.9)],
    super.startAngle = const Angle.radians(-pi * 0.5),
    super.sweepAngle = Angle.full,
    super.angleGap = const Angle.radians(0.005),
    super.corner = 0,
    super.sort,
    ValueConflictStrategy conflictStrategy = ValueConflictStrategy.max,
    super.align = Align.start,
    super.radiusFun,
  }) : super(coordUsePolar: true, valueConflictStrategy: _conflictStrategy(conflictStrategy));

  ValueConflictStrategy get conflictStrategy => valueConflictStrategy;

  static ValueConflictStrategy _conflictStrategy(ValueConflictStrategy strategy) {
    return strategy == ValueConflictStrategy.max || strategy == ValueConflictStrategy.sum
        ? strategy
        : ValueConflictStrategy.max;
  }

  @override
  SunburstAttr generateNodeAttr(TreeNode<D> node) => SunburstAttr();
}

final class SunburstData {
  final Offset center;
  final List<double> radiusList;

  SunburstData({required this.center, required this.radiusList});

  double get maxRadius => radiusList.last;
}

final class SunburstAttr extends ArcLayoutAttr with PartitionAttrMixin {
  @override
  double value = 0;

  void fill({
    double? ir,
    double? or,
    double? maxRadius,
    Angle? startAngle,
    Angle? sweep,
    Angle? padAngle,
    double? cornerRadius,
    Offset? center,
  }) {
    if (ir != null) this.ir = ir;
    if (or != null) this.or = or;
    if (maxRadius != null) this.maxRadius = maxRadius;
    if (startAngle != null) this.startAngle = startAngle;
    if (sweep != null) sweepAngle = sweep;
    if (padAngle != null) this.padAngle = padAngle;
    if (cornerRadius != null) corner = cornerRadius;
    if (center != null) this.center = center;
  }

  @override
  void clearPartition() {
    ir = 0;
    or = 0;
    maxRadius = 0;
    startAngle = Angle.zero;
    sweepAngle = Angle.zero;
    padAngle = Angle.zero;
    corner = 0;
    center = Offset.zero;
  }

  @override
  void setCartesianPartition({
    required double left,
    required double width,
    required double top,
    required double height,
  }) {}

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
  }) {
    fill(
      ir: innerRadius,
      or: outerRadius,
      maxRadius: maxRadius,
      startAngle: startAngle,
      sweep: sweepAngle,
      padAngle: padAngle,
      cornerRadius: cornerRadius,
      center: center,
    );
  }

}
