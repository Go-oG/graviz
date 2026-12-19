import 'dart:ui';

import 'package:graviz/graviz.dart';

import 'constraint_node.dart';
import 'node_constraint.dart';
import 'types.dart';

final class ChainBuilder {
  final String id;
  final List<String> _nodes;
  final AxisDir axis;

  String _startAnchor = constraintParent;
  String _endAnchor = constraintParent;
  Anchor _startSide;
  Anchor _endSide;
  ChainStyle _style = ChainStyle.spread;
  List<double>? _weights;
  double _bias = 0.5;

  ChainBuilder(
    List<String> nodes, {
    this.axis = AxisDir.horizontal,
    required this.id,
  }) : _nodes = List<String>.from(nodes),
       _startSide = axis == AxisDir.horizontal ? Anchor.left : Anchor.top,
       _endSide = axis == AxisDir.horizontal ? Anchor.right : Anchor.bottom;

  ChainBuilder between(
    String startAnchor,
    Anchor startSide,
    String endAnchor,
    Anchor endSide,
  ) {
    _startAnchor = startAnchor;
    _startSide = startSide;
    _endAnchor = endAnchor;
    _endSide = endSide;
    return this;
  }

  ChainBuilder fromStart(String anchor, {Anchor? side}) {
    _startAnchor = anchor;
    _startSide =
        side ?? (axis == AxisDir.horizontal ? Anchor.left : Anchor.top);
    return this;
  }

  ChainBuilder toEnd(String anchor, {Anchor? side}) {
    _endAnchor = anchor;
    _endSide =
        side ?? (axis == AxisDir.horizontal ? Anchor.right : Anchor.bottom);
    return this;
  }

  ChainBuilder spread() {
    _style = ChainStyle.spread;
    _weights = null;
    return this;
  }

  ChainBuilder spreadInside() {
    _style = ChainStyle.spreadInside;
    _weights = null;
    return this;
  }

  ChainBuilder packed({double bias = 0.5}) {
    _style = ChainStyle.packed;
    _weights = null;
    _bias = bias;
    return this;
  }

  ChainBuilder weighted(List<double> weights) {
    _weights = List<double>.from(weights);
    return this;
  }

  ChainNode build() {
    return ChainNode(
      id: id,
      nodes: _nodes,
      axis: axis,
      startAnchor: _startAnchor,
      endAnchor: _endAnchor,
      startSide: _startSide,
      endSide: _endSide,
      style: _style,
      weights: _weights,
      biasValue: _bias,
    );
  }
}

final class ChainNode extends ConstraintNode {
  final List<String> nodes;
  final AxisDir axis;
  final String startAnchor;
  final String endAnchor;
  final Anchor startSide;
  final Anchor endSide;
  final ChainStyle style;
  final List<double>? weights;
  final double biasValue;

  ChainNode({
    required super.id,
    required this.nodes,
    required this.axis,
    required this.startAnchor,
    required this.endAnchor,
    required this.startSide,
    required this.endSide,
    required this.style,
    this.weights,
    this.biasValue = 0.5,
  }) : super(
         isVirtual: true,
         intrinsicSize: Size.zero,
         widthMode: SizeMode.fixed,
         heightMode: SizeMode.fixed,
       ) {
    if (nodes.isEmpty) {
      throw ArgumentError('Chain nodes must not be empty');
    }
    addConstraint(
      ChainConstraint(
        nodes: List<String>.from(nodes),
        axis: axis,
        startAnchor: startAnchor,
        endAnchor: endAnchor,
        startSide: startSide,
        endSide: endSide,
        style: style,
        weights: weights == null ? null : List<double>.from(weights!),
        bias: biasValue,
      ),
    );
  }
}
