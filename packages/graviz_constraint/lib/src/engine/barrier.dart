import 'dart:ui';

import 'constraint_node.dart';
import 'node_constraint.dart';
import 'types.dart';

final class BarrierBuilder {
  final String _id;
  List<String> _nodes = const [];
  Anchor? _direction;
  double _margin = 0;
  bool _allowsGone = true;

  BarrierBuilder(this._id);

  BarrierBuilder nodes(List<String> nodes) {
    _nodes = List<String>.from(nodes);
    return this;
  }

  BarrierBuilder leftOf(List<String> nodes) {
    _nodes = List<String>.from(nodes);
    _direction = Anchor.left;
    return this;
  }

  BarrierBuilder rightOf(List<String> nodes) {
    _nodes = List<String>.from(nodes);
    _direction = Anchor.right;
    return this;
  }

  BarrierBuilder topOf(List<String> nodes) {
    _nodes = List<String>.from(nodes);
    _direction = Anchor.top;
    return this;
  }

  BarrierBuilder bottomOf(List<String> nodes) {
    _nodes = List<String>.from(nodes);
    _direction = Anchor.bottom;
    return this;
  }

  BarrierBuilder direction(Anchor direction) {
    _direction = direction;
    return this;
  }

  BarrierBuilder margin(double value) {
    if (!value.isFinite || value < 0) {
      throw ArgumentError.value(
        value,
        'value',
        'Barrier margin must be finite and nonnegative',
      );
    }
    _margin = value;
    return this;
  }

  BarrierBuilder allowsGone(bool value) {
    _allowsGone = value;
    return this;
  }

  BarrierBuilder startOf(List<String> nodes) =>
      this.nodes(nodes).direction(Anchor.start);

  BarrierBuilder endOf(List<String> nodes) =>
      this.nodes(nodes).direction(Anchor.end);

  BarrierNode build() {
    final direction = _direction;
    if (direction == null) {
      throw StateError('Barrier direction is not set');
    }
    if (_nodes.isEmpty) {
      throw StateError('Barrier nodes are empty');
    }
    return BarrierNode(
      id: _id,
      nodes: _nodes,
      direction: direction,
      margin: _margin,
      allowsGone: _allowsGone,
    );
  }
}

final class BarrierNode extends ConstraintNode {
  final List<String> nodes;
  final Anchor direction;
  final double margin;
  final bool allowsGone;

  BarrierNode({
    required super.id,
    required List<String> nodes,
    required this.direction,
    this.margin = 0,
    this.allowsGone = true,
  }) : nodes = List.unmodifiable(nodes),
       super(
         intrinsicSize: Size.zero,
         widthMode: SizeMode.fixed,
         heightMode: SizeMode.fixed,
         isVirtual: true,
       ) {
    if (nodes.isEmpty) {
      throw ArgumentError('Barrier nodes must not be empty');
    }
    if (!margin.isFinite || margin < 0) {
      throw ArgumentError.value(
        margin,
        'margin',
        'Barrier margin must be finite and nonnegative',
      );
    }
    addConstraint(
      BarrierConstraint(
        nodes: List.unmodifiable(nodes),
        direction: direction,
        margin: margin,
        allowsGone: allowsGone,
      ),
    );
  }
}
