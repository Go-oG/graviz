import 'dart:ui';

import 'package:flutter/rendering.dart' show BoxConstraints;
import 'package:graviz/graviz.dart';

import 'constraint_data.dart';
import 'engine/constraint_node.dart';
import 'engine/measurement.dart';
import 'engine/node_constraint.dart';
import 'engine/types.dart';

/// 约束布局实现
class ConstraintLayout<D extends ConstraintData> extends MarkLayout<List<D>, D, Object?, ConstraintLayoutRuntime<D>>
    with StaticLayoutMixin<List<D>, D, Object?, ConstraintLayoutRuntime<D>> {
  final TextDirection textDirection;
  final SizeMode parentWidthMode;
  final SizeMode parentHeightMode;
  final List<ConstraintData> helpers;

  const ConstraintLayout({
    this.textDirection = TextDirection.ltr,
    this.parentWidthMode = SizeMode.fixed,
    this.parentHeightMode = SizeMode.fixed,
    this.helpers = const [],
  });

  /// 独立求解入口，每次调用使用独立变量以支持多个视图和容器尺寸变化
  Map<String, ConstraintNode> solve(Size size, Iterable<D> data) {
    return measure(
      data,
      constraints: BoxConstraints(maxWidth: size.width, maxHeight: size.height),
    ).nodes;
  }

  /// fixed 轴使用可用上限，wrap 轴按内容测量并遵守传入的上下界
  ConstraintLayoutResult measure(Iterable<D> data, {BoxConstraints constraints = const BoxConstraints()}) {
    return _measureNodes([
      for (final item in data) _createNode(item),
      for (final helper in helpers) _createNode(helper),
    ], constraints);
  }

  ConstraintNode _createNode(ConstraintData data) {
    final node = ConstraintNode(
      id: data.id,
      rawNode: data,
      intrinsicSize: data.intrinsicSize,
      isVirtual: data.isVirtual,
    );
    data.configure(node);
    return node;
  }

  ConstraintLayoutResult _measureNodes(Iterable<ConstraintNode> nodes, BoxConstraints constraints) =>
      measureConstraintNodes(
        nodes,
        constraints: constraints,
        textDirection: textDirection,
        parentWidthMode: parentWidthMode,
        parentHeightMode: parentHeightMode,
      );

  @override
  List<D> resolveData(Mark mark, List<Object?> data) => List<D>.from(data);

  @override
  ConstraintLayoutRuntime<D> invert(
    Context context,
    Mark mark,
    List<D> data,
    List<LeafElement> nodeList,
    ConstraintLayoutRuntime<D>? oldDR,
  ) {
    final elements = <ConstraintNode, LeafElement>{};
    for (final element in nodeList) {
      final origin = element.datum.origin as D;
      final node = _createNode(origin);
      elements[node] = element;
    }
    return ConstraintLayoutRuntime<D>(
      context: context,
      mark: mark,
      data: data,
      sourceElementList: nodeList,
      elements: elements,
      helpers: [for (final helper in helpers) _createNode(helper)],
    );
  }

  @override
  void onLayout(CoreMarkView view, ConstraintLayoutRuntime<D> runtime, LayoutCallback callback) {
    final result = _measureNodes([
      ...runtime.elements.keys,
      ...runtime.helpers,
    ], BoxConstraints(maxWidth: view.width, maxHeight: view.height));
    runtime.parentSize = result.size;
    for (final entry in runtime.elements.entries) {
      entry.value.attr = RectLayoutAttr.fromRect(result.nodes[entry.key.id]!.rect);
    }
  }
}

class ConstraintLayoutRuntime<D extends ConstraintData> extends MarkLayoutRuntime<D> {
  final Map<ConstraintNode, LeafElement> elements;
  final List<ConstraintNode> helpers;
  Size parentSize = Size.zero;

  ConstraintLayoutRuntime({
    required super.context,
    required super.mark,
    required super.data,
    required super.sourceElementList,
    required this.elements,
    required this.helpers,
  }) : super(
         vertexElementList: List.unmodifiable(
           elements.entries
               .where((entry) => !entry.key.isVirtual && constraintVisibility(entry.key) == Visibility.visible)
               .map((entry) => entry.value),
         ),
       );
}

/// 按声明顺序获取最终可见性，确保绘制与求解使用同一规则
Visibility constraintVisibility(ConstraintNode node) {
  var visibility = node.nodeVisibility;
  for (final c in node.constraintList.whereType<VisibilityConstraint>()) {
    visibility = c.visibility;
  }
  return visibility;
}
