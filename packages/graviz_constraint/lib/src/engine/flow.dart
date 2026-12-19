part of 'engine.dart';

/// 换行是离散决策。先读取一轮求解的实际尺寸，下一轮把相对位置写回
/// 同一个约束系统，使指向成员、Flow 或 Barrier 的锚点一起更新。
extension _FlowLayout on ConstraintEngine {
  void _prepareFlow(String id, FlowConstraint flow) {
    ConstraintEngine._nonNegative(flow.horizontalGap, 'horizontalGap');
    ConstraintEngine._nonNegative(flow.verticalGap, 'verticalGap');
    ConstraintEngine._fraction(flow.horizontalBias, 'horizontalBias');
    ConstraintEngine._fraction(flow.verticalBias, 'verticalBias');
    if (!flow.padding.isNonNegative ||
        !flow.padding.horizontal.isFinite ||
        !flow.padding.vertical.isFinite) {
      throw ArgumentError.value(flow.padding, 'padding');
    }
    if (flow.maxElementsWrap != null && flow.maxElementsWrap! < 1) {
      throw ArgumentError.value(flow.maxElementsWrap, 'maxElementsWrap');
    }
    if (flow.horizontalAlign == FlowAlign.baseline) {
      throw ArgumentError('Baseline alignment is vertical');
    }
    final owner = get(id);
    for (final child in flow.nodes) {
      final member = _claim(id, child);
      if (owner.isGone || (owner.isInvisible && member.isVisible)) {
        member.resolveVisibility(owner.nodeVisibility);
      }
    }
  }

  // 首轮用父容器上限为包裹的 Flow 分行。固定尺寸和双侧填充直接使用求解结果。
  ({double limit, bool bounded}) _flowLimit(
    ConstraintNode node,
    _Spec spec,
    AxisDir axis,
  ) {
    final horizontal = axis == AxisDir.horizontal;
    final mode = spec.mode(axis);
    final links = _links(spec);
    final a = links[horizontal ? Anchor.left : Anchor.top];
    final b = links[horizontal ? Anchor.right : Anchor.bottom];
    if (mode == SizeMode.fixed ||
        spec.percent.containsKey(axis) ||
        (_parentExtentKnown(axis) &&
            (mode == SizeMode.matchParent ||
                (mode == SizeMode.matchConstraint &&
                    a != null &&
                    b != null)))) {
      return (
        limit: horizontal ? node.rect.width : node.rect.height,
        bounded: true,
      );
    }
    final double parentLimit = _parentWrap(axis)
        ? _specs[parentId]!.maximum[axis] ?? double.infinity
        : horizontal
        ? parentSize.width
        : parentSize.height;
    final from = a != null ? _target(node, a).value : 0.0;
    final to = b != null && b.targetId != parentId
        ? _target(node, b).value
        : parentLimit + _margin(node, b);
    return (
      limit: math.max(
        0.0,
        math.min(spec.maximum[axis] ?? double.infinity, to - from),
      ),
      bounded: false,
    );
  }

  bool _updateFlows() {
    var changed = false;
    for (final MapEntry(key: id, value: spec) in _specs.entries) {
      final flow = spec.flow;
      if (flow == null || get(id).isGone) continue;
      final node = get(id);
      final horizontal = flow.axis == AxisDir.horizontal;
      final (:limit, :bounded) = _flowLimit(node, spec, flow.axis);
      final items = <_FlowItem>[];
      for (final child in flow.nodes.map(get).where((n) => !n.isGone)) {
        final s = _specs[child.id]!;
        final flexible =
            bounded &&
            flow.wrapMode != FlowWrapMode.aligned &&
            s.mode(flow.axis) == SizeMode.matchConstraint &&
            s.ratio == null &&
            !s.percent.containsKey(flow.axis);
        items.add(
          _FlowItem(
            child.id,
            horizontal ? child.rect.width : child.rect.height,
            horizontal ? child.rect.height : child.rect.width,
            s.baseline,
            weight: flexible ? s.weight[flow.axis] ?? 1 : null,
            min: s.minimum[flow.axis] ?? 0,
            max: s.maximum[flow.axis] ?? double.infinity,
          ),
        );
      }
      final plan = _FlowPlan.compute(
        flow,
        items,
        limit,
        spec.widthMode == SizeMode.wrap ? null : node.rect.width,
        spec.heightMode == SizeMode.wrap ? null : node.rect.height,
        textDirection == TextDirection.rtl,
      );
      if (!plan.matches(spec.plan)) {
        spec.plan = plan;
        spec.intrinsic = plan.intrinsic;
        changed = true;
      }
    }
    return changed;
  }
}

final class _FlowItem {
  final String id;
  double main;
  final double cross;
  final double baseline;
  final double? weight;
  final double min;
  final double max;

  _FlowItem(
    this.id,
    this.main,
    this.cross,
    this.baseline, {
    this.weight,
    required this.min,
    required this.max,
  }) {
    if (weight != null) main = min;
  }
}

final class _FlowPlan {
  final Size intrinsic;
  final Map<String, Offset> offsets;
  final Map<String, double> flexSizes;

  _FlowPlan(this.intrinsic, this.offsets, this.flexSizes);

  bool matches(_FlowPlan? other) {
    if (other == null ||
        (intrinsic.width - other.intrinsic.width).abs() > 1e-7 ||
        (intrinsic.height - other.intrinsic.height).abs() > 1e-7) {
      return false;
    }
    for (final entry in offsets.entries) {
      final previous = other.offsets[entry.key];
      if (previous == null || (previous - entry.value).distance > 1e-7) {
        return false;
      }
    }
    for (final entry in flexSizes.entries) {
      final previous = other.flexSizes[entry.key];
      if (previous == null || (previous - entry.value).abs() > 1e-7) {
        return false;
      }
    }
    return true;
  }

  static double _extent(List<double> sizes, double gap) => sizes.isEmpty
      ? 0
      : sizes.reduce((a, b) => a + b) + (sizes.length - 1) * gap;

  static List<double> _positions(
    List<double> sizes,
    double available,
    double gap,
    ChainStyle style,
    double bias,
  ) {
    final extra = available - _extent(sizes, gap);
    final count = sizes.length;
    var cursor = extra * bias;
    if (count > 1 && extra > 0 && style != ChainStyle.packed) {
      final spread = style == ChainStyle.spread;
      final space = extra / (spread ? count + 1 : count - 1);
      cursor = spread ? space : 0;
      gap += space;
    }
    final positions = <double>[];
    for (final size in sizes) {
      positions.add(cursor);
      cursor += size + gap;
    }
    return positions;
  }

  static double _align(double space, FlowAlign alignment) =>
      switch (alignment) {
        FlowAlign.start => 0,
        FlowAlign.end => space,
        _ => space / 2,
      };

  // 对达到上下界的成员重新分配余量，零权重只占最小尺寸。
  static void _distribute(List<_FlowItem> line, double space) {
    final active = <_FlowItem>[];
    for (final item in line) {
      if ((item.weight ?? 0) > 0) {
        active.add(item);
      } else {
        space -= item.main;
      }
    }
    while (active.isNotEmpty) {
      final scale = space / active.fold(0.0, (sum, item) => sum + item.weight!);
      var total = 0.0;
      for (final item in active) {
        item.main = (scale * item.weight!).clamp(item.min, item.max);
        total += item.main;
      }
      if ((total - space).abs() < 1e-7) break;
      final previous = active.length;
      active.removeWhere((item) {
        final freeze = total > space
            ? item.main == item.min
            : item.main == item.max;
        if (freeze) space -= item.main;
        return freeze;
      });
      if (active.length == previous) break;
    }
  }

  static _FlowPlan compute(
    FlowConstraint flow,
    List<_FlowItem> items,
    double limit,
    double? width,
    double? height,
    bool rtl,
  ) {
    final horizontal = flow.axis == AxisDir.horizontal;
    final padding = flow.padding;
    final mainGap = horizontal ? flow.horizontalGap : flow.verticalGap;
    final crossGap = horizontal ? flow.verticalGap : flow.horizontalGap;
    final mainAlign = horizontal ? flow.horizontalAlign : flow.verticalAlign;
    final crossAlign = horizontal ? flow.verticalAlign : flow.horizontalAlign;
    final aligned = flow.wrapMode == FlowWrapMode.aligned;
    final capacity = math.max(
      0.0,
      limit - (horizontal ? padding.horizontal : padding.vertical),
    );
    final lines = <List<_FlowItem>>[];
    final tracks = <double>[];
    final trackBaselines = <double>[];
    final maxCount = flow.maxElementsWrap ?? items.length;
    var used = 0.0;
    for (final item in items) {
      if (lines.isEmpty ||
          (flow.wrapMode != FlowWrapMode.none &&
              (lines.last.length >= maxCount ||
                  used + mainGap + item.main > capacity + 1e-7))) {
        if (aligned && lines.isNotEmpty) break;
        lines.add([]);
        used = 0;
      }
      if (lines.last.isNotEmpty) used += mainGap;
      lines.last.add(item);
      used += item.main;
    }
    // 对齐模式中后续行可能增大列宽，需以整张网格校验列数。
    if (aligned && lines.isNotEmpty) {
      var count = lines.first.length;
      while (true) {
        tracks.clear();
        trackBaselines.clear();
        for (var col = 0; col < count; col++) {
          var before = 0.0, after = 0.0;
          for (var i = col; i < items.length; i += count) {
            final item = items[i];
            final ascent = mainAlign == FlowAlign.baseline
                ? item.baseline
                : 0.0;
            before = math.max(before, ascent);
            after = math.max(after, item.main - ascent);
          }
          tracks.add(before + after);
          trackBaselines.add(before);
        }
        if (count == 1 || _extent(tracks, mainGap) <= capacity + 1e-7) break;
        count--;
      }
      lines.clear();
      for (var i = 0; i < items.length; i += count) {
        lines.add(items.sublist(i, math.min(i + count, items.length)));
      }
    }
    final crossSizes = <double>[];
    final baselines = <double>[];
    final flexSizes = <String, double>{};
    var naturalMain = _extent(tracks, mainGap);
    for (final line in lines) {
      if (line.any((item) => item.weight != null)) {
        _distribute(line, capacity - mainGap * (line.length - 1));
      }
      var before = 0.0, after = 0.0;
      for (final item in line) {
        if (item.weight != null) flexSizes[item.id] = item.main;
        final ascent = crossAlign == FlowAlign.baseline ? item.baseline : 0.0;
        before = math.max(before, ascent);
        after = math.max(after, item.cross - ascent);
      }
      baselines.add(before);
      crossSizes.add(before + after);
      naturalMain = math.max(
        naturalMain,
        _extent([for (final item in line) item.main], mainGap),
      );
    }
    final naturalCross = _extent(crossSizes, crossGap);
    final intrinsic = Size(
      (horizontal ? naturalMain : naturalCross) + padding.horizontal,
      (horizontal ? naturalCross : naturalMain) + padding.vertical,
    );
    final innerWidth = (width ?? intrinsic.width) - padding.horizontal;
    final innerHeight = (height ?? intrinsic.height) - padding.vertical;
    final crossPositions = _positions(
      crossSizes,
      horizontal ? innerHeight : innerWidth,
      crossGap,
      horizontal ? flow.verticalStyle : flow.horizontalStyle,
      horizontal ? flow.verticalBias : flow.horizontalBias,
    );
    final offsets = <String, Offset>{};
    for (final (row, line) in lines.indexed) {
      final mainSizes = aligned ? tracks : [for (final item in line) item.main];
      final mainPositions = _positions(
        mainSizes,
        horizontal ? innerWidth : innerHeight,
        mainGap,
        horizontal ? flow.horizontalStyle : flow.verticalStyle,
        horizontal ? flow.horizontalBias : flow.verticalBias,
      );
      for (final (col, item) in line.indexed) {
        final main =
            mainPositions[col] +
            (aligned && mainAlign == FlowAlign.baseline
                ? trackBaselines[col] - item.baseline
                : _align(mainSizes[col] - item.main, mainAlign));
        final cross =
            crossPositions[row] +
            (crossAlign == FlowAlign.baseline
                ? baselines[row] - item.baseline
                : _align(crossSizes[row] - item.cross, crossAlign));
        final x = horizontal ? main : cross;
        final y = horizontal ? cross : main;
        final w = horizontal ? item.main : item.cross;
        offsets[item.id] = Offset(
          padding.left + (rtl ? innerWidth - x - w : x),
          padding.top + y,
        );
      }
    }
    return _FlowPlan(intrinsic, offsets, flexSizes);
  }
}
