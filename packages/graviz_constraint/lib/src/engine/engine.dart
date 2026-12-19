import 'dart:math' as math;
import 'dart:ui';

import 'package:cassowary/cassowary.dart';
import 'package:graviz/graviz.dart' hide Priority;

import 'constraint_node.dart';
import 'node_constraint.dart';
import 'types.dart';

part 'flow.dart';

/// 将节点描述编译为线性约束，尺寸和可见性先于锚点统一解析
final class ConstraintEngine {
  final Solver solver;
  final ConstraintNode parent;
  final TextDirection textDirection;
  final Map<String, ConstraintNode> _idMap = {};
  final Map<String, _Spec> _specs = {};
  final Map<String, List<NodeConstraint>> _extra = {};
  final List<Constraint> _compiled = [];
  final Set<Variable> _editingVars = {};
  bool _building = false;
  final Map<AxisDir, double> _cappedParentSizes = {};

  Size get parentSize => parent.rect.size;

  bool get widthMeasuredTooSmall =>
      _isMeasuredTooSmall(AxisDir.horizontal, parentSize.width);

  bool get heightMeasuredTooSmall =>
      _isMeasuredTooSmall(AxisDir.vertical, parentSize.height);

  bool _isMeasuredTooSmall(AxisDir axis, double value) {
    final maximum = _cappedParentSizes[axis];
    return maximum != null && value >= maximum - 1e-7;
  }

  ConstraintEngine(
    this.solver,
    this.parent,
    List<ConstraintNode> nodes, {
    this.textDirection = TextDirection.ltr,
  }) {
    for (final node in [parent, ...nodes]) {
      if (_idMap.containsKey(node.id)) {
        throw ArgumentError("Duplicate constraint id '${node.id}'");
      }
      _nonNegative(node.intrinsicWidth, 'width of ${node.id}');
      _nonNegative(node.intrinsicHeight, 'height of ${node.id}');
      _idMap[node.id] = node;
    }
    if (parent.id != constraintParent) {
      throw ArgumentError('Use ConstraintNode.parent for the parent node');
    }
  }

  String get parentId => parent.id;
  ConstraintNode get(String id) =>
      _idMap[id] ?? (throw ArgumentError("Constraint ID not found: '$id'"));
  List<ConstraintNode> get allNodes => List.unmodifiable(_idMap.values);
  Map<String, ConstraintNode> get nodeMap => Map.unmodifiable(_idMap);

  bool _record(String id, NodeConstraint constraint) {
    get(id);
    if (_building) return false;
    (_extra[id] ??= []).add(constraint);
    return true;
  }

  void _add(Constraint constraint, [double? priority]) {
    constraint.priority = priority ?? Priority.required;
    final result = solver.addConstraint(constraint);
    if (result.isError) {
      throw StateError('Constraint layout: ${result.message}: $constraint');
    }
    _compiled.add(constraint);
  }

  static void _nonNegative(double value, String name) {
    if (!value.isFinite || value < 0) {
      throw ArgumentError.value(value, name, 'Must be finite and nonnegative');
    }
  }

  static void _fraction(double value, String name) {
    if (!value.isFinite || value < 0 || value > 1) {
      throw ArgumentError.value(value, name, 'Must be in [0, 1]');
    }
  }

  Anchor _physical(Anchor anchor) => switch (anchor) {
    Anchor.start =>
      textDirection == TextDirection.ltr ? Anchor.left : Anchor.right,
    Anchor.end =>
      textDirection == TextDirection.ltr ? Anchor.right : Anchor.left,
    _ => anchor,
  };

  bool _horizontal(Anchor anchor) => switch (_physical(anchor)) {
    Anchor.left || Anchor.right || Anchor.centerX => true,
    _ => false,
  };

  Expression _anchor(String id, Anchor side) =>
      get(id).getAnchor(_physical(side));

  void connect(
    String source,
    Anchor sourceAnchor,
    String target,
    Anchor targetAnchor, {
    double margin = 0,
    double? goneMargin,
    double? strength,
  }) {
    final link = AnchorLinkConstraint(
      sourceAnchor: sourceAnchor,
      targetId: target,
      targetAnchor: targetAnchor,
      margin: margin,
      goneMargin: goneMargin,
      strength: strength,
    );
    if (_record(source, link)) return;
    get(target);
    if (_horizontal(sourceAnchor) != _horizontal(targetAnchor)) {
      throw ArgumentError('Cannot connect $sourceAnchor to $targetAnchor');
    }
    final sourcePhysical = _physical(sourceAnchor);
    final targetPhysical = _physical(targetAnchor);
    final valid = switch (sourcePhysical) {
      Anchor.centerX => targetPhysical == Anchor.centerX,
      Anchor.centerY => targetPhysical == Anchor.centerY,
      Anchor.baseline =>
        targetPhysical == Anchor.baseline ||
            targetPhysical == Anchor.top ||
            targetPhysical == Anchor.bottom,
      Anchor.top || Anchor.bottom =>
        targetPhysical == Anchor.top || targetPhysical == Anchor.bottom,
      Anchor.left || Anchor.right =>
        targetPhysical == Anchor.left || targetPhysical == Anchor.right,
      Anchor.start || Anchor.end => false,
    };
    if (!valid) {
      throw ArgumentError('Cannot connect $sourceAnchor to $targetAnchor');
    }
    if (!margin.isFinite || (goneMargin != null && !goneMargin.isFinite)) {
      throw ArgumentError('Margins must be finite');
    }
    if (strength != null &&
        (!strength.isFinite || strength < 0 || strength > Priority.required)) {
      throw ArgumentError.value(strength, 'strength');
    }
    _specs[source]!.links[sourceAnchor] = link;
  }

  void setWidth(String nodeId, SizeMode dimension, {double value = 0}) =>
      _dimension(nodeId, AxisDir.horizontal, dimension, value);
  void setHeight(String nodeId, SizeMode dimension, {double value = 0}) =>
      _dimension(nodeId, AxisDir.vertical, dimension, value);

  void _dimension(String id, AxisDir axis, SizeMode mode, double value) {
    final intrinsic = axis == AxisDir.horizontal
        ? get(id).intrinsicWidth
        : get(id).intrinsicHeight;
    final effectiveValue = mode == SizeMode.wrap ? intrinsic : value;
    if (_record(
      id,
      DimensionConstraint(
        axis: axis,
        mode: mode,
        value: mode == SizeMode.wrap ? null : effectiveValue,
      ),
    )) {
      return;
    }
    _nonNegative(effectiveValue, 'dimension');
    final spec = _specs[id]!;
    spec.percent.remove(axis);
    if (axis == AxisDir.horizontal) {
      spec.widthMode = mode;
      spec.width = effectiveValue;
    } else {
      spec.heightMode = mode;
      spec.height = effectiveValue;
    }
  }

  void setHorizontalBias(String id, double bias) =>
      _bias(id, AxisDir.horizontal, bias);
  void setVerticalBias(String id, double bias) =>
      _bias(id, AxisDir.vertical, bias);
  void _bias(String id, AxisDir axis, double bias) {
    if (_record(id, BiasConstraint(axis, bias))) return;
    _fraction(bias, 'bias');
    _specs[id]!.bias[axis] = bias;
  }

  void setVisibility(String id, Visibility visibility) {
    if (_record(id, VisibilityConstraint(visibility))) return;
    get(id).resolveVisibility(visibility);
  }

  void setChainStyle(String id, AxisDir axis, ChainStyle style) {
    if (_record(id, ChainStyleConstraint(axis, style))) return;
    _specs[id]!.chainStyle[axis] = style;
  }

  void setChainWeight(String id, AxisDir axis, double weight) {
    if (_record(id, ChainWeightConstraint(axis, weight))) return;
    _nonNegative(weight, 'weight');
    _specs[id]!.weight[axis] = weight;
  }

  void setBaselineOffset(String id, double offset) {
    if (_record(id, BaselineOffsetConstraint(offset))) return;
    _nonNegative(offset, 'baseline');
    _specs[id]!.baseline = offset;
  }

  void setDimensionRatio(String id, double ratio) {
    if (_record(id, RatioConstraint(ratio))) return;
    if (!ratio.isFinite || ratio <= 0) {
      throw ArgumentError.value(ratio, 'ratio');
    }
    _specs[id]!.ratio = ratio;
  }

  void setPercent(String id, AxisDir axis, double percent) {
    if (_record(id, PercentConstraint(axis, percent))) return;
    _fraction(percent, 'percent');
    _dimension(id, axis, SizeMode.matchConstraint, 0);
    _specs[id]!.percent[axis] = percent;
  }

  void setSizeBound(String id, AxisDir axis, bool isMin, double value) {
    if (_record(
      id,
      SizeBoundConstraint(axis: axis, isMin: isMin, value: value),
    )) {
      return;
    }
    _nonNegative(value, 'size bound');
    (isMin ? _specs[id]!.minimum : _specs[id]!.maximum)[axis] = value;
  }

  void setWrapBehavior(String id, WrapBehavior behavior) {
    if (_record(id, WrapBehaviorConstraint(behavior))) return;
    _specs[id]!.wrapBehavior = behavior;
  }

  void applyFlow(String id, FlowConstraint flow) {
    if (_record(id, flow)) return;
    _specs[id]!.flow = flow;
  }

  void applyGroup(String id, GroupConstraint group) {
    if (_record(id, group)) return;
    _specs[id]!.group = group;
  }

  void applyPlaceholder(String id, PlaceholderConstraint placeholder) {
    if (_record(id, placeholder)) return;
    _specs[id]!.placeholder = placeholder;
  }

  void applyCircular(String id, String target, double radius, double angle) {
    if (_record(id, CircularConstraint(target, radius, angle))) return;
    get(target);
    _nonNegative(radius, 'radius');
    if (!angle.isFinite) throw ArgumentError.value(angle, 'angle');
    _specs[id]!.circle = CircularConstraint(target, radius, angle);
  }

  void applyGuideline(
    String id, {
    required AxisDir axis,
    required GuidelineMode mode,
    required double value,
    bool useRtl = true,
  }) {
    if (_record(
      id,
      GuidelineConstraint(axis: axis, mode: mode, value: value, useRtl: useRtl),
    )) {
      return;
    }
    _specs[id]!.guideline = GuidelineConstraint(
      axis: axis,
      mode: mode,
      value: value,
      useRtl: useRtl,
    );
  }

  void _buildGuideline(String id, GuidelineConstraint guideline) {
    final axis = guideline.axis;
    final mode = guideline.mode;
    final value = guideline.value;
    final useRtl = guideline.useRtl;
    final node = get(id);
    if (!node.isVirtual) throw ArgumentError('Guideline must be virtual: $id');
    mode == GuidelineMode.percent
        ? _fraction(value, 'percent')
        : _nonNegative(value, 'offset');
    final vertical = axis == AxisDir.vertical;
    final size = vertical ? parent.widthTerm : parent.heightTerm;
    final position = switch (mode) {
      GuidelineMode.percent => size * cm(value),
      GuidelineMode.begin => cm(value).asExpression(),
      GuidelineMode.end => size - cm(value),
    };
    _add(
      (vertical ? node.left : node.top).equals(
        vertical && useRtl && textDirection == TextDirection.rtl
            ? size - position
            : position,
      ),
    );
    _add((vertical ? node.top : node.left).equals(cm(0)));
  }

  void applyBarrier(
    String id, {
    required List<String> nodes,
    required Anchor direction,
    double margin = 0,
    bool allowsGone = true,
  }) {
    if (_record(
      id,
      BarrierConstraint(
        nodes: nodes,
        direction: direction,
        margin: margin,
        allowsGone: allowsGone,
      ),
    )) {
      return;
    }
    _specs[id]!.barrier = BarrierConstraint(
      nodes: List.unmodifiable(nodes),
      direction: direction,
      margin: margin,
      allowsGone: allowsGone,
    );
  }

  void _buildBarrier(String id, BarrierConstraint barrierSpec) {
    final nodes = barrierSpec.nodes;
    final direction = barrierSpec.direction;
    final margin = barrierSpec.margin;
    final allowsGone = barrierSpec.allowsGone;
    if (nodes.isEmpty) throw ArgumentError('Barrier nodes must not be empty');
    _nonNegative(margin, 'barrier margin');
    final side = _physical(direction);
    if (![
      Anchor.left,
      Anchor.right,
      Anchor.top,
      Anchor.bottom,
    ].contains(side)) {
      throw ArgumentError('Invalid barrier direction: $direction');
    }
    final barrier = get(id);
    final horizontal = _horizontal(side);
    final position = horizontal ? barrier.left : barrier.top;
    final minimum = side == Anchor.left || side == Anchor.top;
    _add((horizontal ? barrier.top : barrier.left).equals(cm(0)));
    final targets = nodes
        .map(get)
        .where((node) => allowsGone || !node.isGone)
        .toList();
    if (targets.isEmpty) _add(position.equals(cm(0)));
    for (final node in targets) {
      if (node.id == id) {
        throw ArgumentError('Barrier cannot reference itself: $id');
      }
      final edge = node.getAnchor(side) + cm(margin);
      _add(minimum ? position <= edge : position >= edge);
      _add(position.equals(edge), Priority.weak);
    }
  }

  void applyChain({
    required AxisDir axis,
    required List<String> nodes,
    required String startAnchor,
    required Anchor startSide,
    required String endAnchor,
    required Anchor endSide,
    required ChainStyle style,
    List<double>? weights,
    double bias = 0.5,
  }) {
    final chain = ChainConstraint(
      nodes: nodes,
      axis: axis,
      startAnchor: startAnchor,
      startSide: startSide,
      endAnchor: endAnchor,
      endSide: endSide,
      style: style,
      weights: weights,
      bias: bias,
    );
    if (_record(parentId, chain)) return;
    _chains.add(chain);
  }

  final List<ChainConstraint> _chains = [];
  final Set<(String, AxisDir)> _chained = {};

  Map<Anchor, AnchorLinkConstraint> _links(_Spec spec) {
    final cached = spec.resolvedLinks;
    if (cached != null) return cached;
    final result = <Anchor, AnchorLinkConstraint>{};
    for (final link in spec.links.values.where(
      (c) =>
          c.sourceAnchor != Anchor.left &&
          c.sourceAnchor != Anchor.right &&
          c.sourceAnchor != Anchor.start &&
          c.sourceAnchor != Anchor.end,
    )) {
      result[link.sourceAnchor] = link;
    }
    final logical = spec.links.values.where(
      (c) => c.sourceAnchor == Anchor.start || c.sourceAnchor == Anchor.end,
    );
    // Android 在同一轴存在 start/end 约束时会忽略 left/right 约束
    final links = logical.isNotEmpty
        ? logical
        : spec.links.values.where(
            (c) =>
                c.sourceAnchor == Anchor.left || c.sourceAnchor == Anchor.right,
          );
    for (final link in links) {
      result[_physical(link.sourceAnchor)] = link;
    }
    return spec.resolvedLinks = result;
  }

  double _margin(ConstraintNode node, AnchorLinkConstraint? link) {
    if (link == null || node.isGone) return 0;
    var value = get(link.targetId).isGone
        ? link.goneMargin ?? link.margin
        : link.margin;
    if ((link.sourceAnchor == Anchor.start ||
            link.sourceAnchor == Anchor.end) &&
        textDirection == TextDirection.rtl) {
      value = -value;
    }
    return value;
  }

  Expression _target(ConstraintNode node, AnchorLinkConstraint link) =>
      _anchor(link.targetId, link.targetAnchor) + cm(_margin(node, link));

  // 由辅助对象管理位置的成员不能再被自动链或原来的定位约束接管。
  final Map<String, String> _arrangedBy = {};

  /// 在 Graviz 创建可绘制元素和边之前解析与容器大小无关的配置。
  void prepare() {
    _arrangedBy.clear();
    _specs.clear();
    _chains.clear();
    _chained.clear();
    _building = true;
    try {
      for (final node in _idMap.values) {
        node.resolveVisibility();
        _specs[node.id] = _Spec(node);
      }
      // 全局分阶段执行，确保引用后声明的 gone 节点也能正确解析
      final pending = <(ConstraintNode, NodeConstraint)>[
        for (final node in _idMap.values)
          for (final c in [...node.constraintList, ...?_extra[node.id]])
            (node, c),
      ];
      final orders = pending.map((e) => e.$2.order).toSet().toList()..sort();
      for (final order in orders) {
        for (final (node, c) in pending.where((e) => e.$2.order == order)) {
          c.apply(this, node);
        }
      }
      _prepareHelpers();
    } finally {
      _building = false;
    }
  }

  ConstraintNode _member(String owner, String id) {
    final member = get(id);
    if (member.isVirtual || owner == id) {
      throw ArgumentError(
        "Helper '$owner' requires a non-virtual member: '$id'",
      );
    }
    return member;
  }

  ConstraintNode _claim(String owner, String id) {
    final member = _member(owner, id);
    if (_arrangedBy.containsKey(id)) {
      throw ArgumentError("Node '$id' already belongs to '${_arrangedBy[id]}'");
    }
    _arrangedBy[id] = owner;
    return member;
  }

  void _prepareHelpers() {
    for (final MapEntry(key: id, value: spec) in _specs.entries) {
      final helpers = [
        spec.group,
        spec.placeholder,
        spec.barrier,
        spec.guideline,
        spec.flow,
      ].whereType<NodeConstraint>();
      if (helpers.length > 1 ||
          (helpers.isNotEmpty &&
              spec.barrier == null &&
              (!get(id).isVirtual || id == parentId))) {
        throw ArgumentError("Expected one helper on a virtual node: '$id'");
      }
      final group = spec.group;
      if (group == null) continue;
      for (final member in group.nodes) {
        _member(id, member).resolveVisibility(get(id).nodeVisibility);
      }
    }
    for (final MapEntry(key: id, value: spec) in _specs.entries) {
      if (spec.flow != null) _prepareFlow(id, spec.flow!);
      final slot = spec.placeholder;
      if (slot == null) continue;
      final content = slot.contentId;
      if (content == null) {
        get(id).resolveVisibility(slot.emptyVisibility);
        continue;
      }
      final member = _claim(id, content);
      if (get(id).isGone || (get(id).isInvisible && member.isVisible)) {
        member.resolveVisibility(get(id).nodeVisibility);
      }
      if (member.isGone) get(id).resolveVisibility(Visibility.gone);
      final child = _specs[content]!;
      spec.intrinsic = Size(
        child.widthMode == SizeMode.fixed ? child.width : member.intrinsicWidth,
        child.heightMode == SizeMode.fixed
            ? child.height
            : member.intrinsicHeight,
      );
      spec.baseline = child.baseline;
    }
  }

  void _build() {
    for (final constraint in _compiled.reversed) {
      solver.removeConstraint(constraint);
    }
    _compiled.clear();
    _chained.clear();
    _add(parent.left.equals(cm(0)));
    _add(parent.top.equals(cm(0)));
    for (final axis in AxisDir.values) {
      _buildParentDimension(axis);
    }
    for (final chain in _chains) {
      for (final id in chain.nodes) {
        get(id);
        if (_arrangedBy.containsKey(id)) {
          throw ArgumentError(
            "Node '$id' cannot belong to both a helper and a chain",
          );
        }
        if (!_chained.add((id, chain.axis))) {
          throw ArgumentError(
            'Node $id belongs to multiple chains on ${chain.axis}',
          );
        }
      }
    }
    for (final node in _idMap.values.where((n) => n != parent)) {
      final spec = _specs[node.id]!;
      if (spec.guideline != null) _buildGuideline(node.id, spec.guideline!);
      if (spec.barrier != null) _buildBarrier(node.id, spec.barrier!);
      final owner = _arrangedBy[node.id];
      if (owner != null && _specs[owner]!.placeholder != null) {
        final slot = get(owner);
        _add(node.left.equals(slot.left));
        _add(node.top.equals(slot.top));
        _add(node.widthTerm.equals(slot.widthTerm));
        _add(node.heightTerm.equals(slot.heightTerm));
        _add(
          Term(
            node.baselineOffsetVar,
            1,
          ).equals(cm(node.isGone ? 0 : spec.baseline)),
        );
        continue;
      }
      if (owner != null) {
        final offset = _specs[owner]!.plan?.offsets[node.id] ?? Offset.zero;
        _add(node.left.equals(get(owner).left + cm(offset.dx)));
        _add(node.top.equals(get(owner).top + cm(offset.dy)));
      }
      _buildDimension(node, spec, AxisDir.horizontal);
      _buildDimension(node, spec, AxisDir.vertical);
      _add(
        Term(
          node.baselineOffsetVar,
          1,
        ).equals(cm(node.isGone ? 0 : spec.baseline)),
      );
      if (!node.isGone &&
          spec.ratio != null &&
          (spec.widthMode == SizeMode.matchConstraint ||
              spec.heightMode == SizeMode.matchConstraint)) {
        _add(node.widthTerm.equals(node.heightTerm * cm(spec.ratio!)));
      }
    }
    for (final node in _idMap.values.where((n) => n != parent)) {
      if (!_arrangedBy.containsKey(node.id)) {
        _buildPosition(node, _specs[node.id]!);
      }
    }
    for (final chain in _chains) {
      _buildChain(chain);
    }
    _buildParentWrap();
  }

  bool _parentWrap(AxisDir axis) {
    final spec = _specs[parentId]!;
    return (axis == AxisDir.horizontal ? spec.widthMode : spec.heightMode) ==
        SizeMode.wrap;
  }

  bool _parentExtentKnown(AxisDir axis) {
    if (!_parentWrap(axis) || _cappedParentSizes.containsKey(axis)) return true;
    final spec = _specs[parentId]!;
    return spec.maximum[axis] == (spec.minimum[axis] ?? 0);
  }

  void _buildParentDimension(AxisDir axis) {
    final spec = _specs[parentId]!;
    final horizontal = axis == AxisDir.horizontal;
    final mode = horizontal ? spec.widthMode : spec.heightMode;
    final term = horizontal ? parent.widthTerm : parent.heightTerm;
    if (mode != SizeMode.fixed && mode != SizeMode.wrap) {
      throw ArgumentError('Parent dimensions support only fixed or wrap');
    }
    if (mode == SizeMode.fixed) {
      _add(term.equals(cm(horizontal ? spec.width : spec.height)));
      return;
    }
    final min = spec.minimum[axis] ?? 0;
    final max = spec.maximum[axis];
    if (max != null && min > max) {
      throw ArgumentError('Parent minimum exceeds maximum');
    }
    _add(term >= cm(min));
    final capped = _cappedParentSizes[axis];
    if (capped != null) {
      _add(term <= cm(capped));
    }
    // 包含内容的优先级高于收缩，受限后仍允许另一轴随内容缩小
    _add(term.equals(cm(min)), Priority.weak * 0.001);
  }

  void _buildParentWrap() {
    for (final axis in AxisDir.values) {
      if (!_parentWrap(axis)) continue;
      final startSide = axis == AxisDir.horizontal ? Anchor.left : Anchor.top;
      final endSide = axis == AxisDir.horizontal ? Anchor.right : Anchor.bottom;
      for (final node in _idMap.values) {
        final spec = _specs[node.id]!;
        if (node == parent || node.isGone || _arrangedBy.containsKey(node.id)) {
          continue;
        }
        if (node.isVirtual && !spec.isBoxHelper || !spec.includedInWrap(axis)) {
          continue;
        }
        final links = _links(spec);
        final startLink = links[startSide];
        final endLink = links[endSide];
        final before =
            startLink?.targetId == parentId &&
                _physical(startLink!.targetAnchor) == startSide
            ? _margin(node, startLink)
            : 0.0;
        final after =
            endLink?.targetId == parentId &&
                _physical(endLink!.targetAnchor) == endSide
            ? -_margin(node, endLink)
            : 0.0;
        _add(
          node.getAnchor(startSide) >= parent.getAnchor(startSide) + cm(before),
          Priority.strong,
        );
        _add(
          parent.getAnchor(endSide) >= node.getAnchor(endSide) + cm(after),
          Priority.strong,
        );
      }
    }
  }

  void _buildDimension(ConstraintNode node, _Spec spec, AxisDir axis) {
    final horizontal = axis == AxisDir.horizontal;
    final term = horizontal ? node.widthTerm : node.heightTerm;
    final mode = spec.mode(axis);
    final value = horizontal ? spec.width : spec.height;
    final intrinsic = horizontal ? spec.intrinsic.width : spec.intrinsic.height;
    _add(term >= cm(0));
    if (node.isGone) {
      _add(term.equals(cm(0)));
      return;
    }
    if (mode == SizeMode.fixed || mode == SizeMode.wrap) {
      _add(term.equals(cm(mode == SizeMode.fixed ? value : intrinsic)));
      return;
    }
    if (mode == SizeMode.matchParent) {
      // 包裹轴以固有尺寸作为首选下限，允许其他内容把父容器撑大。
      if (_parentWrap(axis) && spec.includedInWrap(axis)) {
        _add(term >= cm(intrinsic), Priority.medium);
      }
      final links = _links(spec);
      final before = _margin(
        node,
        links[horizontal ? Anchor.left : Anchor.top],
      );
      final after = _margin(
        node,
        links[horizontal ? Anchor.right : Anchor.bottom],
      );
      final parentTerm = horizontal ? parent.widthTerm : parent.heightTerm;
      // 边距总和可能超过可用空间。保持起始位置，用非负下界截断尺寸。
      _add(term.equals(parentTerm - cm(before - after)), Priority.strong);
      return;
    }
    final min = spec.minimum[axis];
    final max = spec.maximum[axis];
    if (min != null && max != null && min > max) {
      throw ArgumentError('Minimum exceeds maximum for ${node.id}');
    }
    if (min != null) _add(term >= cm(min));
    if (max != null) _add(term <= cm(max));
    final percent = spec.percent[axis];
    if (mode == SizeMode.constrainedWrap) {
      final preferred = intrinsic
          .clamp(min ?? 0, max ?? double.infinity)
          .toDouble();
      _add(term <= cm(preferred));
      _add(term.equals(cm(preferred)), Priority.medium);
    } else if (percent != null) {
      _add(
        term.equals(
          (horizontal ? parent.widthTerm : parent.heightTerm) * cm(percent),
        ),
        Priority.strong,
      );
    } else if (mode == SizeMode.matchConstraint &&
        spec.ratio == null &&
        !_chained.contains((node.id, axis))) {
      final owner = _specs[_arrangedBy[node.id]];
      if (owner?.flow != null) {
        final flex = owner!.flow!.axis == axis
            ? owner.plan?.flexSizes[node.id]
            : null;
        _add(
          term.equals(
            cm(
              flex ??
                  intrinsic.clamp(min ?? 0, max ?? double.infinity).toDouble(),
            ),
          ),
        );
        return;
      }
      final links = _links(spec);
      if (spec.flow != null && !_parentExtentKnown(axis)) {
        _add(term.equals(cm(intrinsic)), Priority.medium);
      }
      if (!links.containsKey(horizontal ? Anchor.left : Anchor.top) ||
          !links.containsKey(horizontal ? Anchor.right : Anchor.bottom)) {
        _add(
          term.equals(
            cm(intrinsic.clamp(min ?? 0, max ?? double.infinity).toDouble()),
          ),
        );
      }
    }
  }

  void _buildPosition(ConstraintNode node, _Spec spec) {
    final circle = spec.circle;
    if (circle != null) {
      final radians = circle.angle * math.pi / 180;
      _add(
        node.centerX.equals(
          get(circle.targetId).centerX + cm(circle.radius * math.sin(radians)),
        ),
      );
      _add(
        node.centerY.equals(
          get(circle.targetId).centerY - cm(circle.radius * math.cos(radians)),
        ),
      );
      return;
    }
    final links = _links(spec);
    for (final axis in AxisDir.values) {
      if (_chained.contains((node.id, axis))) continue;
      final horizontal = axis == AxisDir.horizontal;
      final startSide = horizontal ? Anchor.left : Anchor.top;
      final endSide = horizontal ? Anchor.right : Anchor.bottom;
      final start = node.getAnchor(startSide);
      final end = node.getAnchor(endSide);
      final mode = spec.mode(axis);
      final a = links[startSide];
      final b = links[endSide];
      if (!horizontal && links.containsKey(Anchor.baseline)) {
        final link = links[Anchor.baseline]!;
        _add(node.baseline.equals(_target(node, link)), link.strength);
        continue;
      }
      if (mode == SizeMode.matchParent && !node.isGone) {
        _add(start.equals(parent.getAnchor(startSide) + cm(_margin(node, a))));
      } else if (a != null && b != null) {
        final sameTarget =
            a.targetId == b.targetId &&
            _physical(a.targetAnchor) == _physical(b.targetAnchor);
        final targetStart = sameTarget
            ? _anchor(a.targetId, a.targetAnchor)
            : _target(node, a);
        final targetEnd = sameTarget ? targetStart : _target(node, b);
        var bias = spec.bias[axis] ?? 0.5;
        if (horizontal &&
            textDirection == TextDirection.rtl &&
            (spec.links.containsKey(Anchor.start) ||
                spec.links.containsKey(Anchor.end))) {
          bias = 1 - bias;
        }
        if (sameTarget) bias = 0.5;
        final priority = math.min(
          a.strength ?? Priority.required,
          b.strength ?? Priority.required,
        );
        _add(
          ((start - targetStart) * cm(1 - bias)).equals(
            (targetEnd - end) * cm(bias),
          ),
          priority,
        );
        if ((mode == SizeMode.matchConstraint ||
                mode == SizeMode.constrainedWrap) &&
            !node.isGone) {
          _add(start >= targetStart, Priority.strong);
          _add(end <= targetEnd, Priority.strong);
          if (mode == SizeMode.matchConstraint && spec.percent[axis] == null) {
            _add(start.equals(targetStart), Priority.medium);
            _add(end.equals(targetEnd), Priority.medium);
          }
        }
      } else if (a != null) {
        _add(start.equals(_target(node, a)), a.strength);
      } else if (b != null) {
        _add(end.equals(_target(node, b)), b.strength);
      } else if (!node.isVirtual || spec.isBoxHelper) {
        _add(start.equals(cm(0)), Priority.weak);
      }
      final center = links[horizontal ? Anchor.centerX : Anchor.centerY];
      if (center != null) {
        _add(
          node.getAnchor(center.sourceAnchor).equals(_target(node, center)),
          center.strength,
        );
      }
    }
  }

  void _discoverChains() {
    for (final axis in AxisDir.values) {
      final start = axis == AxisDir.horizontal ? Anchor.left : Anchor.top;
      final end = axis == AxisDir.horizontal ? Anchor.right : Anchor.bottom;
      final used = {
        ..._arrangedBy.keys,
        for (final chain in _chains.where((c) => c.axis == axis))
          ...chain.nodes,
      };
      for (final node in _idMap.values.where(
        (n) => n != parent && !n.isVirtual,
      )) {
        if (used.contains(node.id)) continue;
        final links = _links(_specs[node.id]!);
        final a = links[start];
        if (a == null) continue;
        final previous = _links(_specs[a.targetId]!)[end];
        if (previous?.targetId == node.id && _physical(a.targetAnchor) == end) {
          continue;
        }
        final members = [node.id];
        var current = node;
        AnchorLinkConstraint? b;
        while (true) {
          b = _links(_specs[current.id]!)[end];
          if (b == null ||
              b.targetId == parentId ||
              _physical(b.targetAnchor) != start) {
            break;
          }
          final next = get(b.targetId);
          final reverse = _links(_specs[next.id]!)[start];
          if (reverse?.targetId != current.id ||
              _physical(reverse!.targetAnchor) != end) {
            break;
          }
          if (members.contains(next.id)) {
            throw ArgumentError('Closed chain at ${node.id}');
          }
          members.add(next.id);
          current = next;
        }
        if (members.length < 2 || b == null || members.any(used.contains)) {
          continue;
        }
        used.addAll(members);
        final rtl =
            axis == AxisDir.horizontal && textDirection == TextDirection.rtl;
        final head = _specs[rtl ? members.last : members.first]!;
        var bias = head.bias[axis] ?? 0.5;
        if (rtl &&
            (head.links.containsKey(Anchor.start) ||
                head.links.containsKey(Anchor.end))) {
          bias = 1 - bias;
        }
        _chains.add(
          ChainConstraint(
            nodes: members,
            axis: axis,
            startAnchor: a.targetId,
            startSide: _physical(a.targetAnchor),
            endAnchor: b.targetId,
            endSide: _physical(b.targetAnchor),
            style: head.chainStyle[axis] ?? ChainStyle.spread,
            bias: bias,
          ),
        );
      }
    }
  }

  void _buildChain(ChainConstraint chain) {
    final ids = chain.nodes;
    if (ids.isEmpty || ids.toSet().length != ids.length) {
      throw ArgumentError('Chain requires unique nodes');
    }
    _fraction(chain.bias, 'chain bias');
    final horizontal = chain.axis == AxisDir.horizontal;
    if (_horizontal(chain.startSide) != horizontal ||
        _horizontal(chain.endSide) != horizontal) {
      throw ArgumentError('Chain anchors must match its axis');
    }
    if (chain.weights != null) {
      if (chain.weights!.length != ids.length) {
        throw ArgumentError('Weights length must match chain nodes length');
      }
      for (final weight in chain.weights!) {
        _nonNegative(weight, 'weight');
      }
    }
    var members = ids.map(get).toList();
    final reverse =
        horizontal &&
        textDirection == TextDirection.rtl &&
        (chain.startSide == Anchor.start || chain.endSide == Anchor.end);
    if (reverse) members = members.reversed.toList();
    final startSide = horizontal ? Anchor.left : Anchor.top;
    final endSide = horizontal ? Anchor.right : Anchor.bottom;
    Expression start(ConstraintNode n) => n.getAnchor(startSide);
    Expression end(ConstraintNode n) => n.getAnchor(endSide);
    double before(ConstraintNode n) =>
        _margin(n, _links(_specs[n.id]!)[startSide]);
    double after(ConstraintNode n) =>
        -_margin(n, _links(_specs[n.id]!)[endSide]);
    final outerStart = reverse
        ? _anchor(chain.endAnchor, chain.endSide)
        : _anchor(chain.startAnchor, chain.startSide);
    final outerEnd = reverse
        ? _anchor(chain.startAnchor, chain.startSide)
        : _anchor(chain.endAnchor, chain.endSide);
    final visible = members.where((n) => !n.isGone).toList();
    final gaps = <Expression>[];
    Expression cursor = outerStart;
    double margin = 0;
    for (final node in members) {
      margin += before(node);
      if (node.isGone) {
        _add(start(node).equals(cursor + cm(margin)));
      } else {
        gaps.add(start(node) - cursor - cm(margin));
        cursor = end(node);
        margin = after(node);
      }
    }
    gaps.add(outerEnd - cursor - cm(margin));
    if (visible.isEmpty) return;
    // 内容可收缩时先消除负间隙，避免链成员互相覆盖
    for (final gap in gaps) {
      _add(gap >= cm(0), Priority.strong);
    }
    final flexible = visible.where((n) {
      final s = _specs[n.id]!;
      return (horizontal ? s.widthMode : s.heightMode) ==
              SizeMode.matchConstraint &&
          s.ratio == null &&
          s.percent[chain.axis] == null;
    }).toList();
    if (flexible.isNotEmpty) {
      double weight(ConstraintNode n) =>
          chain.weights?[ids.indexOf(n.id)] ??
          _specs[n.id]!.weight[chain.axis] ??
          1;
      final positive = flexible.where((n) => weight(n) > 0).toList();
      for (final node in flexible.where((n) => weight(n) == 0)) {
        _add((horizontal ? node.widthTerm : node.heightTerm).equals(cm(0)));
      }
      for (var i = 1; i < positive.length; i++) {
        final a = positive[i - 1];
        final b = positive[i];
        _add(
          ((end(a) - start(a)) * cm(weight(b))).equals(
            (end(b) - start(b)) * cm(weight(a)),
          ),
          Priority.strong,
        );
      }
      if (positive.isNotEmpty) {
        for (final gap in gaps) {
          _add(gap.equals(cm(0)), Priority.medium);
        }
      }
    }
    final bias = reverse ? 1 - chain.bias : chain.bias;
    if (chain.style == ChainStyle.packed || visible.length == 1) {
      for (final gap in gaps.skip(1).take(gaps.length - 2)) {
        _add(gap.equals(cm(0)));
      }
      _add((gaps.first * cm(1 - bias)).equals(gaps.last * cm(bias)));
    } else if (chain.style == ChainStyle.spreadInside) {
      _add(gaps.first.equals(cm(0)));
      _add(gaps.last.equals(cm(0)));
      for (var i = 2; i < gaps.length - 1; i++) {
        _add(gaps[i].equals(gaps[1]));
      }
    } else {
      for (var i = 1; i < gaps.length; i++) {
        _add(gaps[i].equals(gaps.first));
      }
    }
  }

  void beginDrag(String id) {
    flush();
    final node = get(id);
    for (final variable in [node.xVar, node.yVar]) {
      if (_editingVars.add(variable)) {
        final result = solver.addEditVariable(variable, Priority.strong);
        if (result.isError) throw StateError(result.message);
      }
    }
  }

  void dragTo(String id, double x, double y) {
    final node = get(id);
    if (!x.isFinite || !y.isFinite) {
      throw ArgumentError('Drag position must be finite');
    }
    if (!_editingVars.contains(node.xVar)) {
      throw StateError('Call beginDrag first');
    }
    solver.suggestValueForVariable(node.xVar, x);
    solver.suggestValueForVariable(node.yVar, y);
    solver.flushUpdates();
  }

  void endDrag(String id) {
    final node = get(id);
    for (final variable in [node.xVar, node.yVar]) {
      if (_editingVars.remove(variable)) solver.removeEditVariable(variable);
    }
    solver.flushUpdates();
  }

  Set flush() {
    _cappedParentSizes.clear();
    prepare();
    _discoverChains();
    final changed = <dynamic>{};
    // 先稳定换行和列宽，再判断父容器是否超限，避免用临时几何触发截断。
    final hasFlows = _specs.values.any((s) => s.flow != null);
    for (var pass = 0; pass < (hasFlows ? 12 : 3); pass++) {
      _build();
      changed.addAll(solver.flushUpdates());
      if (hasFlows && _updateFlows()) continue;
      var needsLayout = false;
      for (final axis in AxisDir.values) {
        if (!_parentWrap(axis) || _cappedParentSizes.containsKey(axis)) {
          continue;
        }
        final max = _specs[parentId]!.maximum[axis];
        final value = axis == AxisDir.horizontal
            ? parentSize.width
            : parentSize.height;
        if (max != null && value > max + 1e-7) {
          _cappedParentSizes[axis] = max;
          needsLayout = true;
        }
      }
      if (!needsLayout) return changed;
    }
    throw StateError(
      'Flow did not converge. Check circular dependencies between dimensions and available space.',
    );
  }

  Rect rectOf(String id) {
    flush();
    return get(id).rect;
  }
}

final class _Spec {
  SizeMode widthMode;
  SizeMode heightMode;
  double width;
  double height;
  double baseline;
  Size intrinsic;
  SizeMode mode(AxisDir axis) =>
      axis == AxisDir.horizontal ? widthMode : heightMode;
  WrapBehavior wrapBehavior = WrapBehavior.included;
  bool includedInWrap(AxisDir axis) => switch (wrapBehavior) {
    WrapBehavior.included => true,
    WrapBehavior.horizontalOnly => axis == AxisDir.horizontal,
    WrapBehavior.verticalOnly => axis == AxisDir.vertical,
    WrapBehavior.skipped => false,
  };
  FlowConstraint? flow;
  _FlowPlan? plan;
  bool get isBoxHelper => flow != null || placeholder != null;
  GroupConstraint? group;
  PlaceholderConstraint? placeholder;
  double? ratio;
  CircularConstraint? circle;
  GuidelineConstraint? guideline;
  BarrierConstraint? barrier;
  final Map<Anchor, AnchorLinkConstraint> links = {};
  Map<Anchor, AnchorLinkConstraint>? resolvedLinks;
  final Map<AxisDir, double> bias = {};
  final Map<AxisDir, double> percent = {};
  final Map<AxisDir, double> minimum = {};
  final Map<AxisDir, double> maximum = {};
  final Map<AxisDir, ChainStyle> chainStyle = {};
  final Map<AxisDir, double> weight = {};

  _Spec(ConstraintNode node)
    : intrinsic = node.intrinsicSize,
      widthMode = node.widthMode,
      heightMode = node.heightMode,
      width = node.intrinsicWidth,
      height = node.intrinsicHeight,
      baseline = node.intrinsicHeight;
}
