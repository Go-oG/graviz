import 'dart:ui';

import 'package:graviz/graviz.dart';

import 'constraint_node.dart';
import 'node_constraint.dart';
import 'types.dart';

final class GuidelineBuilder {
  final String _id;
  final bool useRtl;

  GuidelineBuilder(this._id, {this.useRtl = true});

  GuidelineNode verticalPercent(double percent) {
    return GuidelineNode.percent(
      _id,
      axis: AxisDir.vertical,
      value: percent,
      useRtl: useRtl,
    );
  }

  GuidelineNode horizontalPercent(double percent) {
    return GuidelineNode.percent(
      _id,
      axis: AxisDir.horizontal,
      value: percent,
      useRtl: useRtl,
    );
  }

  GuidelineNode verticalBegin(double offset) {
    return GuidelineNode.begin(
      _id,
      axis: AxisDir.vertical,
      value: offset,
      useRtl: useRtl,
    );
  }

  GuidelineNode horizontalBegin(double offset) {
    return GuidelineNode.begin(
      _id,
      axis: AxisDir.horizontal,
      value: offset,
      useRtl: useRtl,
    );
  }

  GuidelineNode verticalEnd(double offset) {
    return GuidelineNode.end(
      _id,
      axis: AxisDir.vertical,
      value: offset,
      useRtl: useRtl,
    );
  }

  GuidelineNode horizontalEnd(double offset) {
    return GuidelineNode.end(
      _id,
      axis: AxisDir.horizontal,
      value: offset,
      useRtl: useRtl,
    );
  }
}

final class GuidelineNode extends ConstraintNode {
  final AxisDir axis;
  final GuidelineMode mode;
  final double value;
  final bool useRtl;

  GuidelineNode.percent(
    String id, {
    this.axis = AxisDir.horizontal,
    required this.value,
    this.useRtl = true,
  }) : mode = GuidelineMode.percent,
       super(
         id: id,
         isVirtual: true,
         intrinsicSize: Size.zero,
         widthMode: SizeMode.fixed,
         heightMode: SizeMode.fixed,
       ) {
    if (!value.isFinite || value < 0 || value > 1) {
      throw ArgumentError.value(
        value,
        'value',
        'Guideline percent must be in [0, 1]',
      );
    }
    addConstraint(
      GuidelineConstraint(axis: axis, mode: mode, value: value, useRtl: useRtl),
    );
  }

  GuidelineNode.begin(
    String id, {
    this.axis = AxisDir.horizontal,
    required this.value,
    this.useRtl = true,
  }) : mode = GuidelineMode.begin,
       super(
         id: id,
         isVirtual: true,
         intrinsicSize: Size.zero,
         widthMode: SizeMode.fixed,
         heightMode: SizeMode.fixed,
       ) {
    if (!value.isFinite || value < 0) {
      throw ArgumentError.value(
        value,
        'value',
        'Guideline offset must be >= 0',
      );
    }
    addConstraint(
      GuidelineConstraint(axis: axis, mode: mode, value: value, useRtl: useRtl),
    );
  }

  GuidelineNode.end(
    String id, {
    this.axis = AxisDir.horizontal,
    required this.value,
    this.useRtl = true,
  }) : mode = GuidelineMode.end,
       super(
         id: id,
         isVirtual: true,
         intrinsicSize: Size.zero,
         widthMode: SizeMode.fixed,
         heightMode: SizeMode.fixed,
       ) {
    if (!value.isFinite || value < 0) {
      throw ArgumentError.value(
        value,
        'value',
        'Guideline offset must be >= 0',
      );
    }
    addConstraint(
      GuidelineConstraint(axis: axis, mode: mode, value: value, useRtl: useRtl),
    );
  }
}
