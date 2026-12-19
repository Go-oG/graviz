import 'dart:ui';

import 'package:cassowary/cassowary.dart';
import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart' hide Priority;

import 'node_constraint.dart';
import 'types.dart';

class ConstraintNode {
  final String id;
  final Object? rawNode;
  final Size intrinsicSize;
  final bool isVirtual;
  final Variable xVar = Variable(0);
  final Variable yVar = Variable(0);
  final Variable widthVar = Variable(0);
  final Variable heightVar = Variable(0);
  final Variable baselineOffsetVar = Variable(0);
  final List<NodeConstraint> _constraintList = [];

  SizeMode widthMode;
  SizeMode heightMode;
  Visibility _declaredVisibility = Visibility.visible;
  Visibility _resolvedVisibility = Visibility.visible;

  Visibility get nodeVisibility => _resolvedVisibility;
  set nodeVisibility(Visibility value) {
    _declaredVisibility = _resolvedVisibility = value;
  }

  // 组和占位符的结果仅对一次求解有效，不能反写为下一轮的初始状态。
  @internal
  void resolveVisibility([Visibility? value]) {
    _resolvedVisibility = value ?? _declaredVisibility;
  }

  ConstraintNode({
    required this.id,
    this.rawNode,
    this.intrinsicSize = Size.zero,
    this.isVirtual = false,
    this.widthMode = SizeMode.wrap,
    this.heightMode = SizeMode.wrap,
  }) {
    baselineOffsetVar.value = intrinsicSize.height;
    widthVar.value = intrinsicSize.width;
    heightVar.value = intrinsicSize.height;
  }

  ConstraintNode.parent(
    double width,
    double height, {
    SizeMode widthMode = SizeMode.fixed,
    SizeMode heightMode = SizeMode.fixed,
  }) : this(
         id: constraintParent,
         intrinsicSize: Size(width, height),
         isVirtual: true,
         widthMode: widthMode,
         heightMode: heightMode,
       );

  /// 普通辅助线等无内容对象仍为零尺寸，Flow 和占位符默认包裹其内容。
  ConstraintNode.virtual(String id) : this(id: id, isVirtual: true);

  Iterable<NodeConstraint> get constraintList =>
      List.unmodifiable(_constraintList);

  double get intrinsicWidth => intrinsicSize.width;

  double get intrinsicHeight => intrinsicSize.height;

  Term get left => Term(xVar, 1);

  Term get top => Term(yVar, 1);

  Term get widthTerm => Term(widthVar, 1);

  Term get heightTerm => Term(heightVar, 1);

  Expression get right => left + widthTerm;

  Expression get bottom => top + heightTerm;

  Expression get centerX => left + (widthTerm * cm(0.5));

  Expression get centerY => top + (heightTerm * cm(0.5));

  Expression get baseline => top + Term(baselineOffsetVar, 1);

  bool get isGone => nodeVisibility == Visibility.gone;

  bool get isInvisible => nodeVisibility == Visibility.invisible;

  bool get isVisible => nodeVisibility == Visibility.visible;

  Expression getAnchor(
    Anchor anchor, {
    TextDirection textDirection = TextDirection.ltr,
  }) {
    switch (anchor) {
      case Anchor.start:
        return textDirection == TextDirection.ltr ? left.asExpression() : right;
      case Anchor.end:
        return textDirection == TextDirection.ltr ? right : left.asExpression();
      case Anchor.left:
        return left.asExpression();
      case Anchor.top:
        return top.asExpression();
      case Anchor.right:
        return right;
      case Anchor.bottom:
        return bottom;
      case Anchor.centerX:
        return centerX;
      case Anchor.centerY:
        return centerY;
      case Anchor.baseline:
        return baseline;
    }
  }

  @protected
  void addConstraint(NodeConstraint c) {
    _constraintList.add(c);
  }

  /// 为布局创建的节点配置辅助线或其它声明式约束
  ConstraintNode constrain(NodeConstraint constraint) {
    addConstraint(constraint);
    return this;
  }

  /// 清除指定源锚点的所有连接，包含被后续连接覆盖的旧声明。
  ConstraintNode clearAnchor(Anchor anchor) {
    _constraintList.removeWhere(
      (c) => c is AnchorLinkConstraint && c.sourceAnchor == anchor,
    );
    return this;
  }

  /// 清除定位，保留尺寸、可见性、链配置和辅助对象。
  ConstraintNode clearPosition({AxisDir? axis}) {
    _constraintList.removeWhere((c) {
      if (c is CircularConstraint) return true;
      if (c is! AnchorLinkConstraint) return false;
      if (axis == null) return true;
      final horizontal = switch (c.sourceAnchor) {
        Anchor.left ||
        Anchor.right ||
        Anchor.start ||
        Anchor.end ||
        Anchor.centerX => true,
        _ => false,
      };
      return horizontal == (axis == AxisDir.horizontal);
    });
    return this;
  }

  /// 重置为固有尺寸和默认可见性，保留 ID、原始数据和测量信息。
  ConstraintNode clearConstraints() {
    _constraintList.clear();
    widthMode = heightMode = SizeMode.wrap;
    nodeVisibility = Visibility.visible;
    return this;
  }

  ConstraintNode leftToRightOf(
    String target, {
    double margin = 0,
    double? goneMargin,
    double? priority,
  }) {
    addConstraint(
      AnchorLinkConstraint(
        sourceAnchor: Anchor.left,
        targetId: target,
        targetAnchor: Anchor.right,
        margin: margin,
        goneMargin: goneMargin,
        strength: priority ?? Priority.required,
      ),
    );
    return this;
  }

  ConstraintNode rightToLeftOf(
    String target, {
    double margin = 0,
    double? goneMargin,
    double? priority,
  }) {
    addConstraint(
      AnchorLinkConstraint(
        sourceAnchor: Anchor.right,
        targetId: target,
        targetAnchor: Anchor.left,
        margin: -margin,
        goneMargin: goneMargin == null ? null : -goneMargin,
        strength: priority ?? Priority.required,
      ),
    );
    return this;
  }

  ConstraintNode rightToRightOf(
    String target, {
    double margin = 0,
    double? goneMargin,
    double? priority,
  }) {
    addConstraint(
      AnchorLinkConstraint(
        sourceAnchor: Anchor.right,
        targetId: target,
        targetAnchor: Anchor.right,
        margin: -margin,
        goneMargin: goneMargin == null ? null : -goneMargin,
        strength: priority ?? Priority.required,
      ),
    );
    return this;
  }

  ConstraintNode topToBottomOf(
    String target, {
    double margin = 0,
    double? goneMargin,
    double? priority,
  }) {
    addConstraint(
      AnchorLinkConstraint(
        sourceAnchor: Anchor.top,
        targetId: target,
        targetAnchor: Anchor.bottom,
        margin: margin,
        goneMargin: goneMargin,
        strength: priority ?? Priority.required,
      ),
    );
    return this;
  }

  ConstraintNode topToTopOf(
    String target, {
    double margin = 0,
    double? goneMargin,
    double? priority,
  }) {
    addConstraint(
      AnchorLinkConstraint(
        sourceAnchor: Anchor.top,
        targetId: target,
        targetAnchor: Anchor.top,
        margin: margin,
        goneMargin: goneMargin,
        strength: priority ?? Priority.required,
      ),
    );
    return this;
  }

  ConstraintNode bottomToTopOf(
    String target, {
    double margin = 0,
    double? goneMargin,
    double? priority,
  }) {
    addConstraint(
      AnchorLinkConstraint(
        sourceAnchor: Anchor.bottom,
        targetId: target,
        targetAnchor: Anchor.top,
        margin: -margin,
        goneMargin: goneMargin == null ? null : -goneMargin,
        strength: priority ?? Priority.required,
      ),
    );
    return this;
  }

  ConstraintNode bottomToBottomOf(
    String target, {
    double margin = 0,
    double? goneMargin,
    double? priority,
  }) {
    addConstraint(
      AnchorLinkConstraint(
        sourceAnchor: Anchor.bottom,
        targetId: target,
        targetAnchor: Anchor.bottom,
        margin: -margin,
        goneMargin: goneMargin == null ? null : -goneMargin,
        strength: priority ?? Priority.required,
      ),
    );
    return this;
  }

  ConstraintNode leftToLeftOf(
    String target, {
    double margin = 0,
    double? goneMargin,
    double? priority,
  }) {
    addConstraint(
      AnchorLinkConstraint(
        sourceAnchor: Anchor.left,
        targetId: target,
        targetAnchor: Anchor.left,
        margin: margin,
        goneMargin: goneMargin,
        strength: priority ?? Priority.required,
      ),
    );
    return this;
  }

  ConstraintNode centerIn(String target) {
    addConstraint(
      AnchorLinkConstraint(
        sourceAnchor: Anchor.centerX,
        targetId: target,
        targetAnchor: Anchor.centerX,
      ),
    );
    addConstraint(
      AnchorLinkConstraint(
        sourceAnchor: Anchor.centerY,
        targetId: target,
        targetAnchor: Anchor.centerY,
      ),
    );
    return this;
  }

  ConstraintNode baselineToBaselineOf(
    String target, {
    double margin = 0,
    double? goneMargin,
    double? priority,
  }) {
    addConstraint(
      AnchorLinkConstraint(
        sourceAnchor: Anchor.baseline,
        targetId: target,
        targetAnchor: Anchor.baseline,
        margin: margin,
        goneMargin: goneMargin,
        strength: priority,
      ),
    );
    return this;
  }

  ConstraintNode centerHorizontallyIn(String target) {
    addConstraint(
      AnchorLinkConstraint(
        sourceAnchor: Anchor.centerX,
        targetId: target,
        targetAnchor: Anchor.centerX,
      ),
    );
    return this;
  }

  ConstraintNode centerVerticallyIn(String target) {
    addConstraint(
      AnchorLinkConstraint(
        sourceAnchor: Anchor.centerY,
        targetId: target,
        targetAnchor: Anchor.centerY,
      ),
    );
    return this;
  }

  ConstraintNode centerHorizontally() => centerHorizontallyIn(constraintParent);

  ConstraintNode centerVertically() => centerVerticallyIn(constraintParent);

  ConstraintNode center() => centerIn(constraintParent);

  ConstraintNode width(double value) {
    addConstraint(
      DimensionConstraint(
        axis: AxisDir.horizontal,
        mode: SizeMode.fixed,
        value: value,
      ),
    );
    return this;
  }

  ConstraintNode height(double value) {
    addConstraint(
      DimensionConstraint(
        axis: AxisDir.vertical,
        mode: SizeMode.fixed,
        value: value,
      ),
    );
    return this;
  }

  ConstraintNode size(double width, double height) =>
      this.width(width).height(height);

  ConstraintNode matchConstraintWidth() {
    addConstraint(
      DimensionConstraint(
        axis: AxisDir.horizontal,
        mode: SizeMode.matchConstraint,
      ),
    );
    return this;
  }

  ConstraintNode widthMatchConstraint() => matchConstraintWidth();

  ConstraintNode matchConstraintHeight() {
    addConstraint(
      DimensionConstraint(
        axis: AxisDir.vertical,
        mode: SizeMode.matchConstraint,
      ),
    );
    return this;
  }

  ConstraintNode heightMatchConstraint() => matchConstraintHeight();

  ConstraintNode wrapWidth({bool constrained = false}) {
    addConstraint(
      DimensionConstraint(
        axis: AxisDir.horizontal,
        mode: constrained ? SizeMode.constrainedWrap : SizeMode.wrap,
      ),
    );
    return this;
  }

  ConstraintNode widthWrapContent() => wrapWidth();

  ConstraintNode wrapHeight({bool constrained = false}) {
    addConstraint(
      DimensionConstraint(
        axis: AxisDir.vertical,
        mode: constrained ? SizeMode.constrainedWrap : SizeMode.wrap,
      ),
    );
    return this;
  }

  ConstraintNode heightWrapContent() => wrapHeight();

  ConstraintNode wrapContent() => wrapWidth().wrapHeight();

  /// 仅控制父容器的包裹测量，不改变可见性和对外锚点。
  ConstraintNode wrapBehaviorInParent(WrapBehavior behavior) {
    addConstraint(WrapBehaviorConstraint(behavior));
    return this;
  }

  ConstraintNode sizeWrapContent() => wrapContent();

  ConstraintNode matchParentWidth() {
    addConstraint(
      DimensionConstraint(axis: AxisDir.horizontal, mode: SizeMode.matchParent),
    );
    return this;
  }

  ConstraintNode widthMatchParent() => matchParentWidth();

  ConstraintNode matchParentHeight() {
    addConstraint(
      DimensionConstraint(axis: AxisDir.vertical, mode: SizeMode.matchParent),
    );
    return this;
  }

  ConstraintNode heightMatchParent() => matchParentHeight();

  ConstraintNode matchParent({double margin = 0}) {
    return leftToLeftOf(constraintParent, margin: margin)
        .rightToRightOf(constraintParent, margin: margin)
        .topToTopOf(constraintParent, margin: margin)
        .bottomToBottomOf(constraintParent, margin: margin)
        .matchConstraintWidth()
        .matchConstraintHeight();
  }

  ConstraintNode widthHeightRatio(double ratio) {
    addConstraint(RatioConstraint(ratio));
    return this;
  }

  /// 设置宽高比，等价于 Android ConstraintLayout 的 dimensionRatio
  ConstraintNode dimensionRatio(double ratio) => widthHeightRatio(ratio);

  ConstraintNode ratio(double ratio) => widthHeightRatio(ratio);

  ConstraintNode horizontalBias(double bias) {
    addConstraint(BiasConstraint(AxisDir.horizontal, bias));
    return this;
  }

  ConstraintNode bias(double value) => horizontalBias(value);

  ConstraintNode verticalBias(double bias) {
    addConstraint(BiasConstraint(AxisDir.vertical, bias));
    return this;
  }

  ConstraintNode verticalChainBias(double value) => verticalBias(value);

  ConstraintNode horizontalChainBias(double value) => horizontalBias(value);

  ConstraintNode horizontalChainStyle(ChainStyle style) {
    addConstraint(ChainStyleConstraint(AxisDir.horizontal, style));
    return this;
  }

  ConstraintNode verticalChainStyle(ChainStyle style) {
    addConstraint(ChainStyleConstraint(AxisDir.vertical, style));
    return this;
  }

  ConstraintNode horizontalWeight(double weight) {
    addConstraint(ChainWeightConstraint(AxisDir.horizontal, weight));
    return this;
  }

  ConstraintNode verticalWeight(double weight) {
    addConstraint(ChainWeightConstraint(AxisDir.vertical, weight));
    return this;
  }

  ConstraintNode baselineOffset(double offset) {
    addConstraint(BaselineOffsetConstraint(offset));
    return this;
  }

  ConstraintNode visibility(Visibility visibility) {
    addConstraint(VisibilityConstraint(visibility));
    return this;
  }

  ConstraintNode visible() => visibility(Visibility.visible);

  ConstraintNode invisible() => visibility(Visibility.invisible);

  ConstraintNode gone() => visibility(Visibility.gone);

  ConstraintNode minWidth(double min) {
    addConstraint(
      SizeBoundConstraint(axis: AxisDir.horizontal, isMin: true, value: min),
    );
    return this;
  }

  ConstraintNode maxWidth(double max) {
    addConstraint(
      SizeBoundConstraint(axis: AxisDir.horizontal, isMin: false, value: max),
    );
    return this;
  }

  ConstraintNode minHeight(double min) {
    addConstraint(
      SizeBoundConstraint(axis: AxisDir.vertical, isMin: true, value: min),
    );
    return this;
  }

  ConstraintNode maxHeight(double max) {
    addConstraint(
      SizeBoundConstraint(axis: AxisDir.vertical, isMin: false, value: max),
    );
    return this;
  }

  ConstraintNode baselineToTopOf(
    String target, {
    double margin = 0,
    double? goneMargin,
    double? priority,
  }) {
    addConstraint(
      AnchorLinkConstraint(
        sourceAnchor: Anchor.baseline,
        targetId: target,
        targetAnchor: Anchor.top,
        margin: margin,
        goneMargin: goneMargin,
        strength: priority,
      ),
    );
    return this;
  }

  ConstraintNode baselineToBottomOf(
    String target, {
    double margin = 0,
    double? goneMargin,
    double? priority,
  }) {
    addConstraint(
      AnchorLinkConstraint(
        sourceAnchor: Anchor.baseline,
        targetId: target,
        targetAnchor: Anchor.bottom,
        margin: margin,
        goneMargin: goneMargin,
        strength: priority,
      ),
    );
    return this;
  }

  ConstraintNode startToStartOf(
    String target, {
    double margin = 0,
    double? goneMargin,
    double? priority,
  }) => _relative(
    Anchor.start,
    target,
    Anchor.start,
    margin,
    goneMargin,
    priority,
  );

  ConstraintNode startToEndOf(
    String target, {
    double margin = 0,
    double? goneMargin,
    double? priority,
  }) =>
      _relative(Anchor.start, target, Anchor.end, margin, goneMargin, priority);

  ConstraintNode endToStartOf(
    String target, {
    double margin = 0,
    double? goneMargin,
    double? priority,
  }) => _relative(
    Anchor.end,
    target,
    Anchor.start,
    -margin,
    goneMargin == null ? null : -goneMargin,
    priority,
  );

  ConstraintNode endToEndOf(
    String target, {
    double margin = 0,
    double? goneMargin,
    double? priority,
  }) => _relative(
    Anchor.end,
    target,
    Anchor.end,
    -margin,
    goneMargin == null ? null : -goneMargin,
    priority,
  );

  ConstraintNode _relative(
    Anchor source,
    String target,
    Anchor side,
    double margin,
    double? goneMargin,
    double? priority,
  ) {
    addConstraint(
      AnchorLinkConstraint(
        sourceAnchor: source,
        targetId: target,
        targetAnchor: side,
        margin: margin,
        goneMargin: goneMargin,
        strength: priority,
      ),
    );
    return this;
  }

  ConstraintNode widthPercent(double percent) {
    addConstraint(PercentConstraint(AxisDir.horizontal, percent));
    return this;
  }

  ConstraintNode heightPercent(double percent) {
    addConstraint(PercentConstraint(AxisDir.vertical, percent));
    return this;
  }

  /// 角度以正上方为零点，沿顺时针方向增加
  ConstraintNode circularTo(
    String target, {
    required double radius,
    required double angle,
  }) {
    addConstraint(CircularConstraint(target, radius, angle));
    return this;
  }

  /// 为一次布局创建独立变量，保留约束描述和测量信息
  ConstraintNode copyWith({Size? intrinsicSize}) {
    final copy = ConstraintNode(
      id: id,
      rawNode: rawNode,
      intrinsicSize: intrinsicSize ?? this.intrinsicSize,
      isVirtual: isVirtual,
      widthMode: widthMode,
      heightMode: heightMode,
    );
    copy.nodeVisibility = _declaredVisibility;
    copy._constraintList.addAll(_constraintList);
    return copy;
  }

  Rect get rect =>
      Rect.fromLTWH(xVar.value, yVar.value, widthVar.value, heightVar.value);
}
