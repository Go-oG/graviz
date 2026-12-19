import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:graviz/graviz.dart';

import 'constraint_node.dart';
import 'engine.dart';
import 'types.dart';

/// 应用到单个布局节点的约束
sealed class NodeConstraint {
  const NodeConstraint();

  /// 约束的应用顺序，与求解时的约束强度相互独立
  int get order;

  /// 把当前约束添加到 [engine] 中的 [node] 上
  void apply(ConstraintEngine engine, ConstraintNode node);
}

/// 将当前节点的一个锚点连接到目标节点或父容器的锚点
///
/// 例如将 [Anchor.start] 连接到父容器的 [Anchor.start]，
/// 即可在切换文字方向时让起始边距随之切换
final class AnchorLinkConstraint extends NodeConstraint {
  /// 当前节点上参与连接的锚点
  final Anchor sourceAnchor;

  /// 目标节点标识，使用 [constraintParent] 可连接到父容器
  final String targetId;

  /// 目标锚点，必须与 [sourceAnchor] 位于同一轴且类型兼容
  final Anchor targetAnchor;

  /// 两个锚点之间的边距，单位为逻辑像素
  final double margin;

  /// 目标节点处于 [Visibility.gone] 时使用的边距，未指定时沿用 [margin]
  final double? goneMargin;

  /// 求解器使用的约束强度，留空时由布局引擎决定
  final double? strength;

  /// 创建从 [sourceAnchor] 到 [targetId] 的 [targetAnchor] 的连接
  const AnchorLinkConstraint({
    required this.sourceAnchor,
    required this.targetId,
    required this.targetAnchor,
    this.margin = 0,
    this.goneMargin,
    this.strength,
  });

  /// 将连接和边距传递给 [ConstraintEngine.connect]
  @override
  void apply(ConstraintEngine engine, ConstraintNode node) {
    engine.connect(
      node.id,
      sourceAnchor,
      targetId,
      targetAnchor,
      margin: margin,
      goneMargin: goneMargin,
      strength: strength,
    );
  }

  @override
  int get order => 10;
}

enum GuidelineMode { percent, begin, end }

final class GuidelineConstraint extends NodeConstraint {
  final AxisDir axis;
  final GuidelineMode mode;
  final double value;
  final bool useRtl;

  const GuidelineConstraint({
    required this.axis,
    required this.mode,
    required this.value,
    this.useRtl = true,
  });

  @override
  int get order => 4;

  @override
  void apply(ConstraintEngine engine, ConstraintNode node) {
    engine.applyGuideline(
      node.id,
      axis: axis,
      mode: mode,
      value: value,
      useRtl: useRtl,
    );
  }
}

final class BarrierConstraint extends NodeConstraint {
  final List<String> nodes;
  final Anchor direction;

  final double margin;
  final bool allowsGone;

  const BarrierConstraint({
    required this.nodes,
    required this.direction,
    this.margin = 0,
    this.allowsGone = true,
  });

  @override
  int get order => 9;

  @override
  void apply(ConstraintEngine engine, ConstraintNode node) {
    engine.applyBarrier(
      node.id,
      nodes: nodes,
      direction: direction,
      margin: margin,
      allowsGone: allowsGone,
    );
  }
}

final class ChainConstraint extends NodeConstraint {
  final List<String> nodes;
  final AxisDir axis;
  final String startAnchor;
  final String endAnchor;
  final Anchor startSide;
  final Anchor endSide;
  final ChainStyle style;
  final List<double>? weights;
  final double bias;

  const ChainConstraint({
    required this.nodes,
    required this.axis,
    required this.startAnchor,
    required this.endAnchor,
    required this.startSide,
    required this.endSide,
    required this.style,
    this.weights,
    this.bias = 0.5,
  });

  @override
  int get order => 20;

  @override
  void apply(ConstraintEngine engine, ConstraintNode node) {
    engine.applyChain(
      axis: axis,
      nodes: nodes,
      startAnchor: startAnchor,
      startSide: startSide,
      endAnchor: endAnchor,
      endSide: endSide,
      style: style,
      weights: weights,
      bias: bias,
    );
  }
}

final class DimensionConstraint extends NodeConstraint {
  final AxisDir axis;
  final SizeMode mode;
  final double? value;

  const DimensionConstraint({
    required this.axis,
    required this.mode,
    this.value,
  });

  @override
  void apply(ConstraintEngine engine, ConstraintNode node) {
    if (axis == AxisDir.horizontal) {
      engine.setWidth(node.id, mode, value: value ?? node.intrinsicWidth);
    } else {
      engine.setHeight(node.id, mode, value: value ?? node.intrinsicHeight);
    }
  }

  @override
  int get order => 5;
}

final class BiasConstraint extends NodeConstraint {
  final AxisDir axis;
  final double bias;

  const BiasConstraint(this.axis, this.bias);

  @override
  void apply(ConstraintEngine engine, ConstraintNode node) {
    if (axis == AxisDir.horizontal) {
      engine.setHorizontalBias(node.id, bias);
    } else {
      engine.setVerticalBias(node.id, bias);
    }
  }

  @override
  int get order => 15;
}

final class ChainStyleConstraint extends NodeConstraint {
  final AxisDir axis;
  final ChainStyle style;

  const ChainStyleConstraint(this.axis, this.style);

  @override
  int get order => 15;

  @override
  void apply(ConstraintEngine engine, ConstraintNode node) =>
      engine.setChainStyle(node.id, axis, style);
}

final class ChainWeightConstraint extends NodeConstraint {
  final AxisDir axis;
  final double weight;

  const ChainWeightConstraint(this.axis, this.weight);

  @override
  int get order => 15;

  @override
  void apply(ConstraintEngine engine, ConstraintNode node) =>
      engine.setChainWeight(node.id, axis, weight);
}

final class RatioConstraint extends NodeConstraint {
  final double ratio;

  const RatioConstraint(this.ratio);

  @override
  int get order => 5;

  @override
  void apply(ConstraintEngine engine, ConstraintNode node) {
    engine.setDimensionRatio(node.id, ratio);
  }
}

final class BaselineOffsetConstraint extends NodeConstraint {
  final double offset;

  const BaselineOffsetConstraint(this.offset);

  @override
  void apply(ConstraintEngine engine, ConstraintNode node) {
    engine.setBaselineOffset(node.id, offset);
  }

  @override
  int get order => 5;
}

final class VisibilityConstraint extends NodeConstraint {
  final Visibility visibility;

  const VisibilityConstraint(this.visibility);

  @override
  void apply(ConstraintEngine engine, ConstraintNode node) {
    engine.setVisibility(node.id, visibility);
  }

  @override
  int get order => 1;
}

final class SizeBoundConstraint extends NodeConstraint {
  final AxisDir axis;
  final bool isMin;
  final double value;

  const SizeBoundConstraint({
    required this.axis,
    required this.isMin,
    required this.value,
  });

  @override
  void apply(ConstraintEngine engine, ConstraintNode node) {
    engine.setSizeBound(node.id, axis, isMin, value);
  }

  @override
  int get order => 5;
}

final class PercentConstraint extends NodeConstraint {
  final AxisDir axis;
  final double percent;

  const PercentConstraint(this.axis, this.percent);

  @override
  int get order => 5;

  @override
  void apply(ConstraintEngine engine, ConstraintNode node) =>
      engine.setPercent(node.id, axis, percent);
}

final class CircularConstraint extends NodeConstraint {
  final String targetId;
  final double radius;
  final double angle;

  const CircularConstraint(this.targetId, this.radius, this.angle);

  @override
  int get order => 10;

  @override
  void apply(ConstraintEngine engine, ConstraintNode node) =>
      engine.applyCircular(node.id, targetId, radius, angle);
}

/// 将组节点的可见性应用于成员。多个组按声明顺序覆盖。
final class GroupConstraint extends NodeConstraint {
  final List<String> nodes;

  const GroupConstraint({required this.nodes});

  @override
  int get order => 2;

  @override
  void apply(ConstraintEngine engine, ConstraintNode node) =>
      engine.applyGroup(node.id, this);
}

/// 将内容移到虚拟占位符。空槽默认不可见，仍可通过固定尺寸预留空间。
final class PlaceholderConstraint extends NodeConstraint {
  final String? contentId;
  final Visibility emptyVisibility;

  const PlaceholderConstraint({
    this.contentId,
    this.emptyVisibility = Visibility.invisible,
  });

  @override
  int get order => 3;

  @override
  void apply(ConstraintEngine engine, ConstraintNode node) =>
      engine.applyPlaceholder(node.id, this);
}

/// 按给定顺序排列成员，保持扁平布局，外部节点仍可引用成员锚点。
final class FlowConstraint extends NodeConstraint {
  final List<String> nodes;
  final AxisDir axis;
  final FlowWrapMode wrapMode;
  final int? maxElementsWrap;
  final double horizontalGap;
  final double verticalGap;
  final EdgeInsets padding;
  final ChainStyle horizontalStyle;
  final ChainStyle verticalStyle;
  final double horizontalBias;
  final double verticalBias;
  final FlowAlign horizontalAlign;
  final FlowAlign verticalAlign;

  const FlowConstraint({
    required this.nodes,
    this.axis = AxisDir.horizontal,
    this.wrapMode = FlowWrapMode.none,
    this.maxElementsWrap,
    this.horizontalGap = 0,
    this.verticalGap = 0,
    this.padding = EdgeInsets.zero,
    this.horizontalStyle = ChainStyle.spread,
    this.verticalStyle = ChainStyle.spread,
    this.horizontalBias = 0.5,
    this.verticalBias = 0.5,
    this.horizontalAlign = FlowAlign.center,
    this.verticalAlign = FlowAlign.center,
  });

  @override
  int get order => 3;

  @override
  void apply(ConstraintEngine engine, ConstraintNode node) =>
      engine.applyFlow(node.id, this);
}

final class WrapBehaviorConstraint extends NodeConstraint {
  final WrapBehavior behavior;

  const WrapBehaviorConstraint(this.behavior);

  @override
  int get order => 5;

  @override
  void apply(ConstraintEngine engine, ConstraintNode node) =>
      engine.setWrapBehavior(node.id, behavior);
}
