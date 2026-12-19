import 'dart:ui';

import 'package:flutter/rendering.dart' show BoxConstraints;
import 'package:graviz/graviz.dart';

import 'constraint_data.dart';
import 'constraint_set.dart';
import 'engine/constraint_node.dart';
import 'engine/measurement.dart';
import 'engine/types.dart';
import 'motion.dart';
import 'motion_binding.dart';

/// 约束布局实现
class ConstraintLayout<D extends ConstraintData>
    extends MarkLayout<List<D>, D, Object?, ConstraintLayoutRuntime<D>>
    with StaticLayoutMixin<List<D>, D, Object?, ConstraintLayoutRuntime<D>> {
  final TextDirection textDirection;
  final SizeMode parentWidthMode;
  final SizeMode parentHeightMode;
  final List<ConstraintData> helpers;
  final ConstraintSet? constraintSet;

  const ConstraintLayout({
    this.textDirection = TextDirection.ltr,
    this.parentWidthMode = SizeMode.fixed,
    this.parentHeightMode = SizeMode.fixed,
    this.helpers = const [],
    this.constraintSet,
  });

  /// 独立求解入口，每次调用使用独立变量以支持多个视图和容器尺寸变化
  Map<String, ConstraintNode> solve(Size size, Iterable<D> data) {
    return measure(
      data,
      constraints: BoxConstraints(maxWidth: size.width, maxHeight: size.height),
    ).nodes;
  }

  /// fixed 轴使用可用上限，wrap 轴按内容测量并遵守传入的上下界
  ConstraintLayoutResult measure(
    Iterable<D> data, {
    BoxConstraints constraints = const BoxConstraints(),
  }) {
    return _measureNodes([
      for (final item in data) _createNode(item),
      ..._createHelpers(),
    ], constraints);
  }

  /// 预先求解过渡，各状态分别应用于一组独立的节点。
  MotionTimeline resolveMotion(
    MotionTransition transition,
    Iterable<D> data, {
    required BoxConstraints constraints,
  }) {
    final templates = [
      for (final item in data) _createNode(item),
      ..._createHelpers(),
    ];
    return transition.resolve(
      (set) => _measureNodes(nodesForState(templates, set), constraints),
    );
  }

  /// 为当前 Mark 创建独立的动态布局适配器。多个适配器可共享控制器。
  MotionConstraintLayout<D> animated(MotionController controller) =>
      MotionConstraintLayout(this, controller);

  ConstraintNode _createNode(ConstraintData data) =>
      createConstraintNode(data, constraintSet);

  List<ConstraintNode> _createHelpers() => [
    for (final helper in [...helpers, ...?constraintSet?.allHelpers])
      _createNode(helper),
  ];

  ConstraintLayoutResult _measureNodes(
    Iterable<ConstraintNode> nodes,
    BoxConstraints constraints,
  ) => measureConstraintNodes(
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
  ) => _runtime(context, mark, data, nodeList, animated: false);

  ConstraintLayoutRuntime<D> _runtime(
    Context context,
    Mark mark,
    List<D> data,
    List<LeafElement> nodeList, {
    required bool animated,
  }) {
    final elements = <ConstraintNode, LeafElement>{};
    for (final element in nodeList) {
      final origin = element.datum.origin as D;
      final node = _createNode(origin);
      elements[node] = element;
    }
    final helperNodes = _createHelpers();
    if (!animated) {
      prepareConstraintNodes([...elements.keys, ...helperNodes], textDirection);
    }
    return ConstraintLayoutRuntime<D>(
      context: context,
      mark: mark,
      data: data,
      sourceElementList: nodeList,
      elements: elements,
      helpers: helperNodes,
    );
  }

  @override
  void onLayout(
    CoreMarkView view,
    ConstraintLayoutRuntime<D> runtime,
    LayoutCallback callback,
  ) {
    final result = _measureNodes([
      ...runtime.elements.keys,
      ...runtime.helpers,
    ], BoxConstraints(maxWidth: view.width, maxHeight: view.height));
    runtime.parentSize = result.size;
    for (final entry in runtime.elements.entries) {
      entry.value.attr = RectLayoutAttr.fromRect(
        result.nodes[entry.key.id]!.rect,
      );
    }
  }
}

class ConstraintLayoutRuntime<D extends ConstraintData>
    extends MarkLayoutRuntime<D> {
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
  }) : super(vertexElementList: const []);

  @override
  Iterable<LeafElement> get vertexElementList => elements.entries
      .where((entry) => !entry.key.isVirtual && entry.key.isVisible)
      .map((entry) => entry.value);
}

/// 在已有 Mark 上播放约束动画，继续使用原始数据的编码、样式和交互。
class MotionConstraintLayout<D extends ConstraintData>
    extends MarkLayout<List<D>, D, Object?, ConstraintLayoutRuntime<D>> {
  final ConstraintLayout<D> layout;
  final MotionBinding _binding;

  MotionConstraintLayout(this.layout, MotionController controller)
    : _binding = MotionBinding(controller);

  @override
  bool get isDynamicLayout => true;

  @override
  List<D> resolveData(Mark mark, List<Object?> data) =>
      layout.resolveData(mark, data);

  @override
  ConstraintLayoutRuntime<D> invert(
    Context context,
    Mark mark,
    List<D> data,
    List<LeafElement> nodeList,
    ConstraintLayoutRuntime<D>? oldDR,
  ) => layout._runtime(context, mark, data, nodeList, animated: true);

  @override
  void doLayout(
    CoreMarkView view,
    ConstraintLayoutRuntime<D> runtime,
    LayoutCallback refresher,
  ) {
    _binding.start(
      view: view,
      callback: refresher,
      templates: [...runtime.elements.keys, ...runtime.helpers],
      elements: runtime.elements,
      textDirection: layout.textDirection,
      parentWidthMode: layout.parentWidthMode,
      parentHeightMode: layout.parentHeightMode,
      apply: (frame) {
        runtime.parentSize = frame.size;
        for (final entry in runtime.elements.entries) {
          if (!entry.key.isVirtual) {
            entry.value.attr = RectLayoutAttr.fromRect(entry.key.rect);
          }
        }
      },
    );
  }

  @override
  void stopLayout() => _binding.stop();
}
