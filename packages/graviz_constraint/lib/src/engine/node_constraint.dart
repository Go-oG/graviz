import 'package:graviz/graviz.dart';

import 'constraint_node.dart';
import 'engine.dart';
import 'types.dart';

sealed class NodeConstraint {
  const NodeConstraint();

  int get order;

  void apply(ConstraintEngine engine, ConstraintNode node);
}

final class AnchorLinkConstraint extends NodeConstraint {
  final Anchor sourceAnchor;
  final String targetId;
  final Anchor targetAnchor;
  final double margin;
  final double? goneMargin;
  final double? strength;

  const AnchorLinkConstraint({
    required this.sourceAnchor,
    required this.targetId,
    required this.targetAnchor,
    this.margin = 0,
    this.goneMargin,
    this.strength,
  });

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

  const GuidelineConstraint({required this.axis, required this.mode, required this.value, this.useRtl = true});

  @override
  int get order => 4;

  @override
  void apply(ConstraintEngine engine, ConstraintNode node) {
    engine.applyGuideline(node.id, axis: axis, mode: mode, value: value, useRtl: useRtl);
  }
}

final class BarrierConstraint extends NodeConstraint {
  final List<String> nodes;
  final Anchor direction;

  final double margin;
  final bool allowsGone;

  const BarrierConstraint({required this.nodes, required this.direction, this.margin = 0, this.allowsGone = true});

  @override
  int get order => 9;

  @override
  void apply(ConstraintEngine engine, ConstraintNode node) {
    engine.applyBarrier(node.id, nodes: nodes, direction: direction, margin: margin, allowsGone: allowsGone);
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

  const DimensionConstraint({required this.axis, required this.mode, this.value});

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
  void apply(ConstraintEngine engine, ConstraintNode node) => engine.setChainStyle(node.id, axis, style);
}

final class ChainWeightConstraint extends NodeConstraint {
  final AxisDir axis;
  final double weight;

  const ChainWeightConstraint(this.axis, this.weight);

  @override
  int get order => 15;

  @override
  void apply(ConstraintEngine engine, ConstraintNode node) => engine.setChainWeight(node.id, axis, weight);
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

  const SizeBoundConstraint({required this.axis, required this.isMin, required this.value});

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
  void apply(ConstraintEngine engine, ConstraintNode node) => engine.setPercent(node.id, axis, percent);
}

final class CircularConstraint extends NodeConstraint {
  final String targetId;
  final double radius;
  final double angle;

  const CircularConstraint(this.targetId, this.radius, this.angle);

  @override
  int get order => 10;

  @override
  void apply(ConstraintEngine engine, ConstraintNode node) => engine.applyCircular(node.id, targetId, radius, angle);
}
