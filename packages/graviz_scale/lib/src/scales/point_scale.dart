import '../../graviz_scale.dart';

/// 没有带宽的点位分类尺度
class PointScale<D> extends BandScale<D> {
  PointScale({
    required super.domain,
    super.range = const [0, 1],
    super.align = 0.5,
    super.round = false,
    super.padding = 0,
    super.compare,
    super.unknown,
    super.axisMode,
    super.flex,
    super.labelAlign,
  }) : super(paddingInner: 1, paddingOuter: 0);

  /// 点位尺度固定内部间距为 1
  @override
  num getPaddingInner() => 1;

  /// 点位尺度使用 padding 作为外部间距
  @override
  num getPaddingOuter() => padding;

  @override
  ScaleType get scaleType => ScaleType.point;
}
