import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart' hide Visibility;
import 'package:graviz/graviz.dart' show AxisDir;

import 'constraint_data.dart';
import 'constraint_set.dart';
import 'engine/constraint_node.dart';
import 'engine/measurement.dart';
import 'engine/node_constraint.dart';
import 'engine/types.dart';
import 'motion.dart';

/// 将同一套约束用于 Flutter 子组件，自动测量内容尺寸与字母基线。
/// 默认包裹内容，紧约束下填满容器。方向默认继承 Directionality。
class ConstraintPanel extends MultiChildRenderObjectWidget {
  final SizeMode parentWidthMode;
  final SizeMode parentHeightMode;
  final TextDirection? textDirection;
  final List<ConstraintData> helpers;
  final ConstraintSet? constraintSet;
  final MotionController? motion;

  const ConstraintPanel({
    super.key,
    this.parentWidthMode = SizeMode.wrap,
    this.parentHeightMode = SizeMode.wrap,
    this.textDirection,
    this.helpers = const [],
    this.constraintSet,
    this.motion,
    required List<ConstraintChild> super.children,
  }) : assert(motion == null || constraintSet == null);

  TextDirection _direction(BuildContext context) =>
      textDirection ?? Directionality.maybeOf(context) ?? TextDirection.ltr;

  @override
  RenderBox createRenderObject(BuildContext context) =>
      _RenderConstraintPanel(this, _direction(context));

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderBox renderObject,
  ) {
    (renderObject as _RenderConstraintPanel).update(this, _direction(context));
  }
}

class ConstraintPanelParentData extends ContainerBoxParentData<RenderBox> {
  String? id;
  ConfigureConstraint? configure;
  bool visible = true;
  double opacity = 1;
  Matrix4? transform;
}

/// 通过 id 参与同一面板内的约束，不会增加额外的 RenderBox。
class ConstraintChild extends ParentDataWidget<ConstraintPanelParentData> {
  final String id;
  final ConfigureConstraint? configure;

  const ConstraintChild({
    super.key,
    required this.id,
    this.configure,
    required super.child,
  });

  @override
  Type get debugTypicalAncestorWidgetClass => ConstraintPanel;

  @override
  void applyParentData(RenderObject renderObject) {
    final data = renderObject.parentData! as ConstraintPanelParentData;
    if (data.id == id && data.configure == configure) return;
    data.id = id;
    data.configure = configure;
    renderObject.parent?.markNeedsLayout();
  }
}

class _RenderConstraintPanel extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, ConstraintPanelParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, ConstraintPanelParentData> {
  ConstraintPanel _panel;
  TextDirection _direction;

  _RenderConstraintPanel(this._panel, this._direction);

  MotionSampler _sampler = MotionSampler();
  BoxConstraints? _lastBounds;

  @override
  bool get alwaysNeedsCompositing => _panel.motion != null;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _panel.motion?.addListener(_tick);
  }

  @override
  void detach() {
    _panel.motion?.removeListener(_tick);
    super.detach();
  }

  // 进度变化只采样。子组件、方向或外部布局变化则重新测量关键帧。
  void _tick() => super.markNeedsLayout();

  @override
  void markNeedsLayout() {
    _sampler.invalidate();
    super.markNeedsLayout();
  }

  void update(ConstraintPanel panel, TextDirection direction) {
    if (_panel.motion != panel.motion) {
      if (attached) {
        _panel.motion?.removeListener(_tick);
        panel.motion?.addListener(_tick);
      }
      _sampler = MotionSampler();
      markNeedsCompositingBitsUpdate();
    }
    _panel = panel;
    _direction = direction;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! ConstraintPanelParentData) {
      child.parentData = ConstraintPanelParentData();
    }
  }

  ConstraintPanelParentData _data(RenderBox child) =>
      child.parentData! as ConstraintPanelParentData;

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _layout(constraints, dry: true);

  @override
  void performLayout() {
    size = _layout(constraints, dry: false);
  }

  Size _layout(BoxConstraints bounds, {required bool dry}) {
    final motion = _panel.motion;
    if (!dry && bounds != _lastBounds) {
      _lastBounds = bounds;
      _sampler.invalidate();
    }
    ConstraintLayoutResult measure(ConstraintSet? set) =>
        _solve(bounds, set, dry: dry);
    final frame = motion == null
        ? MotionFrame.fromLayout(measure(_panel.constraintSet))
        : _sampler.sample(motion, measure, dry: dry);
    if (!dry) {
      for (var child = firstChild; child != null; child = childAfter(child)) {
        final data = _data(child);
        final node = frame[data.id!];
        data.offset = node.rect.topLeft;
        data.opacity = node.opacity;
        data.transform = _transform(node);
        if (data.visible != node.isVisible) {
          data.visible = node.isVisible;
          markNeedsSemanticsUpdate();
        }
        child.layout(
          BoxConstraints.tight(node.rect.size),
          parentUsesSize: true,
        );
      }
    }
    return bounds.constrain(frame.size);
  }

  Matrix4? _transform(MotionNodeFrame node) {
    if (node.rotation == 0 && node.scaleX == 1 && node.scaleY == 1) return null;
    final cx = node.rect.width / 2, cy = node.rect.height / 2;
    return Matrix4.identity()
      ..translateByDouble(cx, cy, 0, 1)
      ..rotateZ(node.rotation * math.pi / 180)
      ..scaleByDouble(node.scaleX, node.scaleY, 1, 1)
      ..translateByDouble(-cx, -cy, 0, 1);
  }

  ConstraintLayoutResult _solve(
    BoxConstraints bounds,
    ConstraintSet? set, {
    required bool dry,
  }) {
    final helpers = [
      for (final data in [..._panel.helpers, ...?set?.allHelpers])
        createConstraintNode(data, set),
    ];
    final children = <RenderBox, _ChildMeasurement>{};
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final data = _data(child);
      final measurement = _ChildMeasurement(child, bounds.loosen(), dry: dry);
      final node = ConstraintNode(
        id: data.id!,
        intrinsicSize: measurement.size,
      );
      data.configure?.call(node);
      set?.applyTo(node);
      measurement.configure(node);
      children[child] = measurement;
    }

    // 宽度可能由锚点、链或占位符决定。用求解后的宽度复测换行文本，
    // 再让依赖文本高度和基线的节点参与下一轮求解。
    for (var pass = 0; pass < 5; pass++) {
      final result = measureConstraintNodes(
        [
          for (final measurement in children.values) measurement.node,
          ...helpers,
        ],
        constraints: bounds,
        textDirection: _direction,
        parentWidthMode: _panel.parentWidthMode,
        parentHeightMode: _panel.parentHeightMode,
      );
      var changed = false;
      for (final measurement in children.values) {
        final node = result.nodes[measurement.node.id]!;
        if (node.isGone) continue;
        if (measurement.remeasure(node.rect.size, bounds)) changed = true;
      }
      if (!changed) return result;
    }
    throw StateError('ConstraintPanel child measurements did not converge');
  }

  @override
  bool paintsChild(RenderBox child) => _data(child).visible;

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    for (var child = firstChild; child != null; child = childAfter(child)) {
      if (paintsChild(child)) visitor(child);
    }
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    super.applyPaintTransform(child, transform);
    final local = _data(child).transform;
    if (local != null) transform.multiply(local);
  }

  void _paintChild(PaintingContext context, Offset origin, RenderBox child) {
    final data = _data(child);
    final local = data.transform;
    void draw(PaintingContext context, Offset offset) =>
        context.paintChild(child, offset);
    void transformed(PaintingContext context, Offset offset) {
      if (local == null) {
        draw(context, offset);
      } else {
        context.pushTransform(needsCompositing, offset, local, draw);
      }
    }

    final offset = origin + data.offset;
    if (data.opacity < 1) {
      context.pushOpacity(offset, (data.opacity * 255).round(), transformed);
    } else {
      transformed(context, offset);
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (var child = firstChild; child != null; child = childAfter(child)) {
      if (paintsChild(child)) _paintChild(context, offset, child);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (var child = lastChild; child != null; child = childBefore(child)) {
      if (!paintsChild(child)) continue;
      final target = child;
      final data = _data(target);
      bool hit(BoxHitTestResult result, Offset p) =>
          target.hitTest(result, position: p);
      if (data.transform == null) {
        if (result.addWithPaintOffset(
          offset: data.offset,
          position: position,
          hitTest: hit,
        )) {
          return true;
        }
      } else {
        final transform = Matrix4.identity();
        applyPaintTransform(target, transform);
        if (result.addWithPaintTransform(
          transform: transform,
          position: position,
          hitTest: hit,
        )) {
          return true;
        }
      }
    }
    return false;
  }
}

class _ChildMeasurement {
  final RenderBox child;
  final bool dry;
  late ConstraintNode node;
  late Size size;
  double? _baseline;
  bool _autoBaseline = true;
  bool _wrapHeight = true;

  _ChildMeasurement(this.child, BoxConstraints bounds, {required this.dry}) {
    size = _measure(bounds);
    _baseline = _readBaseline(bounds);
  }

  Size _measure(BoxConstraints bounds) {
    if (dry) return child.getDryLayout(bounds);
    child.layout(bounds, parentUsesSize: true);
    return child.size;
  }

  double? _readBaseline(BoxConstraints bounds) => dry
      ? child.getDryBaseline(bounds, TextBaseline.alphabetic)
      : child.getDistanceToBaseline(TextBaseline.alphabetic, onlyReal: true);

  void configure(ConstraintNode configured) {
    node = configured;
    var mode = node.heightMode;
    for (final constraint in node.constraintList) {
      if (constraint is BaselineOffsetConstraint) _autoBaseline = false;
      if (constraint is DimensionConstraint &&
          constraint.axis == AxisDir.vertical) {
        mode = constraint.mode;
      }
      if (constraint is PercentConstraint &&
          constraint.axis == AxisDir.vertical) {
        mode = SizeMode.matchConstraint;
      }
    }
    _wrapHeight = mode == SizeMode.wrap || mode == SizeMode.constrainedWrap;
    if (_autoBaseline && _baseline != null) node.baselineOffset(_baseline!);
  }

  bool remeasure(Size solved, BoxConstraints bounds) {
    if ((solved.width - size.width).abs() < 1e-7 &&
        (solved.height - size.height).abs() < 1e-7) {
      return false;
    }
    final next = BoxConstraints(
      minWidth: solved.width,
      maxWidth: solved.width,
      minHeight: _wrapHeight ? 0 : solved.height,
      maxHeight: _wrapHeight ? bounds.maxHeight : solved.height,
    );
    size = _measure(next);
    final baseline = _autoBaseline ? _readBaseline(next) : _baseline;
    final intrinsic = Size(
      node.intrinsicWidth,
      _wrapHeight ? size.height : node.intrinsicHeight,
    );
    if (intrinsic == node.intrinsicSize && _baseline == baseline) return false;
    _baseline = baseline;
    node = node.copyWith(intrinsicSize: intrinsic);
    if (_autoBaseline) node.baselineOffset(baseline ?? intrinsic.height);
    return true;
  }
}
