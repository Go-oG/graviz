import 'dart:ui';

import 'package:flutter/rendering.dart' show BoxConstraints;
import 'package:graviz_constraint/graviz_constraint.dart';
import 'package:graviz_constraint/src/engine/measurement.dart';

/// 旧引擎用例继续用节点描述，布局用例由数据配置新建的节点
class NodeFixtureData extends ConstraintData {
  final ConstraintNode template;

  const NodeFixtureData(this.template);

  @override
  String get id => template.id;

  @override
  Size get intrinsicSize => template.intrinsicSize;

  @override
  bool get isVirtual => template.isVirtual;

  @override
  void configure(ConstraintNode node) {
    node.widthMode = template.widthMode;
    node.heightMode = template.heightMode;
    node.nodeVisibility = template.nodeVisibility;
    for (final constraint in template.constraintList) {
      node.constrain(constraint);
    }
  }
}

/// 底层求解测试独立于业务数据布局接口
class NodeFixtureSolver {
  final TextDirection textDirection;
  final SizeMode parentWidthMode;
  final SizeMode parentHeightMode;

  const NodeFixtureSolver({
    this.textDirection = TextDirection.ltr,
    this.parentWidthMode = SizeMode.fixed,
    this.parentHeightMode = SizeMode.fixed,
  });

  ConstraintLayoutResult measure(
    Iterable<ConstraintNode> nodes, {
    BoxConstraints constraints = const BoxConstraints(),
  }) => measureConstraintNodes(
    nodes.map((node) => node.copyWith()),
    constraints: constraints,
    textDirection: textDirection,
    parentWidthMode: parentWidthMode,
    parentHeightMode: parentHeightMode,
  );

  Map<String, ConstraintNode> solve(
    Size size,
    Iterable<ConstraintNode> nodes,
  ) => measure(
    nodes,
    constraints: BoxConstraints(maxWidth: size.width, maxHeight: size.height),
  ).nodes;
}
