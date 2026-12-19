import 'dart:ui';

import 'package:cassowary/cassowary.dart';
import 'package:flutter/rendering.dart' show BoxConstraints;

import 'constraint_node.dart';
import 'engine.dart';
import 'types.dart';

/// 渲染运行时在获知视图尺寸前就需要过滤隐藏节点和关联边。
void prepareConstraintNodes(
  List<ConstraintNode> nodes,
  TextDirection textDirection,
) {
  ConstraintEngine(
    Solver(),
    ConstraintNode.parent(0, 0),
    nodes,
    textDirection: textDirection,
  ).prepare();
}

/// 供布局适配器共享的底层测量流程
ConstraintLayoutResult measureConstraintNodes(
  Iterable<ConstraintNode> nodes, {
  BoxConstraints constraints = const BoxConstraints(),
  TextDirection textDirection = TextDirection.ltr,
  SizeMode parentWidthMode = SizeMode.fixed,
  SizeMode parentHeightMode = SizeMode.fixed,
}) {
  if (!constraints.isNormalized ||
      !constraints.minWidth.isFinite ||
      !constraints.minHeight.isFinite) {
    throw ArgumentError.value(
      constraints,
      'constraints',
      'Minimum dimensions must be finite and bounds normalized',
    );
  }
  if ((parentWidthMode == SizeMode.fixed && !constraints.hasBoundedWidth) ||
      (parentHeightMode == SizeMode.fixed && !constraints.hasBoundedHeight)) {
    throw ArgumentError(
      'Fixed parent dimensions require finite maximum constraints',
    );
  }
  final copies = nodes.toList();
  final parent =
      ConstraintNode.parent(
          constraints.hasBoundedWidth ? constraints.maxWidth : 0,
          constraints.hasBoundedHeight ? constraints.maxHeight : 0,
          widthMode: parentWidthMode,
          heightMode: parentHeightMode,
        )
        ..minWidth(constraints.minWidth)
        ..minHeight(constraints.minHeight);
  if (constraints.hasBoundedWidth) parent.maxWidth(constraints.maxWidth);
  if (constraints.hasBoundedHeight) parent.maxHeight(constraints.maxHeight);
  final engine = ConstraintEngine(
    Solver(),
    parent,
    copies,
    textDirection: textDirection,
  );
  engine.flush();
  return ConstraintLayoutResult(
    size: engine.parentSize,
    nodes: Map.unmodifiable({for (final node in copies) node.id: node}),
    widthMeasuredTooSmall: engine.widthMeasuredTooSmall,
    heightMeasuredTooSmall: engine.heightMeasuredTooSmall,
  );
}

/// 父容器测量结果及同一次求解的子节点几何
class ConstraintLayoutResult {
  final Size size;
  final Map<String, ConstraintNode> nodes;
  final bool widthMeasuredTooSmall;
  final bool heightMeasuredTooSmall;

  const ConstraintLayoutResult({
    required this.size,
    required this.nodes,
    required this.widthMeasuredTooSmall,
    required this.heightMeasuredTooSmall,
  });
}
