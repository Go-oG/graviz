import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

typedef AxisLabelPlacement = ({Offset position, Alignment align, LabelStyle style});
typedef AxisLabelPlacer = AxisLabelPlacement? Function(AxisLabel, Scale, NormalizedRange, AxisLabelInfo);

class AxisLabelShape extends Text2 {
  AxisLabelInfo _label;
  AxisLabelInfo get label => _label;
  late final Object diffKey;

  AxisLabelShape(
    AxisLabelInfo label, {
    super.align,
    super.alignPoint,
    LabelStyle labelStyle = const LabelStyle(),
    Angle rotate = Angle.zero,
  }) : _label = label,
       super(
         text: label.label,
         labelStyle: !rotate.isZero && labelStyle.rotate.isZero ? labelStyle.copyWith(rotate: rotate) : labelStyle,
       ) {
    this.rotate = !rotate.isZero ? rotate : labelStyle.rotate;
    diffKey = Pair(label.value, label.label);
  }

  AxisLabelShape.at(AxisLabelInfo label, AxisLabelPlacement placement)
    : this(label, alignPoint: placement.position, align: placement.align, labelStyle: placement.style);

  bool canReusePlacement(AxisLabelInfo label, AxisLabelPlacement placement) =>
      runtimeType == AxisLabelShape &&
      text == label.label &&
      show &&
      labelStyle == placement.style &&
      maxWidth == null &&
      maxHeight == null;

  void reusePlacement(AxisLabelInfo label, AxisLabelPlacement placement) {
    _label = label;
    mAlignPoint = placement.position;
    mAlign = placement.align;
    rotate = placement.style.rotate;
    alpha = 1;
    labelLine = null;
    labelLinePath = null;
  }

  void setOpacity(double opacity) {
    final value = opacity.clamp(0.0, 1.0).toDouble();
    if (alpha == value) return;
    alpha = value;
  }

  /// 仅复用标准标签且排版参数一致的对象，自定义子类保留自己的构建逻辑
  bool canReuse(AxisLabelShape target) {
    return runtimeType == AxisLabelShape &&
        target.runtimeType == AxisLabelShape &&
        diffKey == target.diffKey &&
        text == target.text &&
        show == target.show &&
        labelStyle == target.labelStyle &&
        maxWidth == target.maxWidth &&
        maxHeight == target.maxHeight;
  }

  /// 使用当前文字缓存计算目标标签的边界，避免为碰撞检测重新排版
  Rect targetBoundary(AxisLabelShape target) => boundaryAt(target.mAlignPoint, target.mAlign);

  /// 更新标签元数据和绘制状态，保留兼容的文字布局
  void reuse(AxisLabelShape target) {
    assert(canReuse(target));
    _label = target.label;
    mAlignPoint = target.mAlignPoint;
    mAlign = target.mAlign;
    rotate = target.rotate;
    alpha = target.alpha;
    show = target.show;
    labelLine = target.labelLine;
    labelLinePath = target.labelLinePath;
  }

  bool sameTarget(AxisLabelShape target) {
    return offset == target.offset && text == target.text && labelStyle == target.labelStyle && rotate == target.rotate;
  }

  void lerpPosition(Offset from, Offset to, double t) {
    update(position: Offset.lerp(from, to, t));
  }

  AxisLabelFrame pickSnap() {
    return AxisLabelFrame(pos: mAlignPoint, alpha: alpha);
  }

  @override
  String toString() {
    return 'AxisLabelShape{label: $label}';
  }
}
