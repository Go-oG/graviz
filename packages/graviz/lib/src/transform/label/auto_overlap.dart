import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

/// 根据 Mark、坐标系和实际图形选择标签避让策略
///
/// 饼图外侧有足够空间时使用 [SpiderLabelLayout]
/// 可通过 [DataLabel.ignoreViewportClip] 让整个外侧标签参与绘制
class AutoOverlapTransform extends LabelTransform {
  /// 达到此密度时增加平移的尝试次数
  final double lowThreshold;

  /// 达到此密度时使用最大的平移尝试次数
  final double highThreshold;

  /// 发生碰撞的标签比例达到此值时增加平移的尝试次数
  final double collisionThreshold;

  final bool autoRotate;

  const AutoOverlapTransform({
    this.lowThreshold = 0.1,
    this.highThreshold = 0.35,
    this.collisionThreshold = 0.3,
    this.autoRotate = false,
  });

  @override
  List<Object?> get props => [lowThreshold, highThreshold, collisionThreshold];

  @override
  void transform(MarkView view, Iterable<MarkElement> elements, Boundary viewport) {
    final candidates = <MarkElement>[];
    final states = <_LabelState>[];
    final active = <_LabelState>[];
    for (final element in elements) {
      final before = active.length;
      for (final label in element.labels) {
        final state = _LabelState(label);
        states.add(state);
        if (state.hasBounds) active.add(state);
      }
      if (active.length > before) candidates.add(element);
    }
    if (active.isEmpty) {
      return;
    }

    final mark = view.mark;
    final coord = view.coord;
    final config = mark.label;
    final collisions = _collisionCount(active);
    var useSpider = false;
    if (mark is IntervalMark && (coord is ThetaCoordView || coord is PolarCoordView) && config != null) {
      final positions = candidates.map(mark.getLabelPosition).toSet();
      useSpider =
          positions.every(_isOuterPosition) &&
          (collisions > 0 || positions.contains(LabelPosition.spider)) &&
          _canDrawOutside(mark, config, candidates) &&
          _isPie(candidates);
    }
    if (collisions == 0 && !useSpider) {
      return;
    }

    final bounds = viewport.asRect;
    final axes = coord is GridCoordView && bounds.isFinite && !bounds.isEmpty
        ? _shiftAxes(view, coord, candidates)
        : const <AxisDim>[];
    const hide = HideOverlapTransform();
    if (!useSpider && axes.isEmpty) {
      hide.transform(view, candidates, viewport);
      return;
    }

    var bestCount = -1;
    var bestDistance = double.infinity;
    var best = const <_LabelState>[];

    void tryLayout(LabelTransform strategy) {
      for (final state in states) {
        state.restore();
      }
      strategy.transform(view, candidates, viewport);

      final spider = strategy is SpiderLabelLayout;
      final changesBounds = !spider && strategy is! HideOverlapTransform;
      for (final state in states) {
        if (!state.hasBounds || (changesBounds && state.movesOutside(bounds))) state.restore();
      }
      if (strategy is! HideOverlapTransform) hide.transform(view, candidates, viewport);

      var count = 0;
      var distance = 0.0;
      for (final state in active) {
        if (!state.label.show) continue;
        count++;
        distance += (state.label.offset - state.offset).distanceSquared;
      }
      final preferable = spider || (strategy is! RotateLabelTransform && distance < bestDistance);
      if (count > bestCount || (count == bestCount && preferable)) {
        bestCount = count;
        bestDistance = distance;
        best = [for (final state in states) _LabelState(state.label)];
      }
    }

    tryLayout(hide);

    if (useSpider) {
      tryLayout(const SpiderLabelLayout());
    }

    if (axes.isNotEmpty) {
      final density =
          active.fold(0.0, (area, state) => area + state.bounds.width * state.bounds.height) /
          (bounds.width * bounds.height);
      final collisionRate = collisions / active.length;
      final iterations = density >= highThreshold
          ? 8
          : collisionRate >= collisionThreshold
          ? 7
          : density >= lowThreshold
          ? 5
          : 3;
      for (final axis in axes) {
        for (final step in const [-2.0, 2.0]) {
          tryLayout(
            axis.isX
                ? ShiftXOverlapTransform(step: step, maxIterationCount: iterations)
                : ShiftYOverlapTransform(step: step, maxIterationCount: iterations),
          );
        }
      }

      if (bestCount < active.length && autoRotate && active.every((state) => state.style.rotate.isZero)) {
        tryLayout(const RotateLabelTransform(angle: Angle.degrees(-45)));
      }
    }

    for (final state in best) {
      state.restore();
    }
  }

  int _collisionCount(List<_LabelState> states) {
    if (states.length < 2) return 0;
    final tree = RTree<_LabelState>((state) => state.bounds)..addAll(states);
    return states.where((state) {
      return tree.searchSingle(
            state.bounds,
            (other) => !identical(other, state) && other.bounds.overlaps(state.bounds),
          ) !=
          null;
    }).length;
  }

  bool _isOuterPosition(LabelPosition position) =>
      position == LabelPosition.top || position == LabelPosition.outside || position == LabelPosition.spider;

  bool _canDrawOutside(Mark mark, DataLabel config, List<MarkElement> elements) {
    if (!mark.clip || config.ignoreViewportClip) {
      return true;
    }
    // 只有引导线的绘制范围与圆盘视口相交时，外侧标签才会进入绘制流程
    return config.labelLine?.canDrawStroke == true && elements.every((element) => element.labels.length == 1);
  }

  bool _isPie(List<MarkElement> elements) {
    final first = elements.first.boundary;
    if (first is! PolarBoundary) {
      return false;
    }

    const full = math.pi * 2;
    final spans = <(double, double)>[];
    for (final element in elements) {
      final sector = element.boundary;
      if (sector is! PolarBoundary ||
          sector.center != first.center ||
          (sector.ir - first.ir).abs() > kAccuracy ||
          (sector.or - first.or).abs() > kAccuracy) {
        return false;
      }

      // 以真实扇区的角度判断是否位于同一个环上，跨过零度的扇区拆成两段。
      final a = sector.startAngle.radians;
      final b = sector.endAngle.radians;
      final sweep = (b - a).abs();
      if (!sweep.isFinite || sweep > full + kAccuracy) {
        return false;
      }
      if (sweep <= kAccuracy || sector.or <= sector.ir) {
        continue;
      }

      final start = math.min(a, b) % full;
      final end = start + sweep;
      spans.add((start, math.min(end, full)));
      if (end > full + kAccuracy) spans.add((0, end - full));
    }

    spans.sort((a, b) => a.$1.compareTo(b.$1));
    for (var i = 1; i < spans.length; i++) {
      if (spans[i].$1 < spans[i - 1].$2 - kAccuracy) {
        return false;
      }
    }
    return spans.isNotEmpty;
  }

  List<AxisDim> _shiftAxes(MarkView view, GridCoordView coord, List<MarkElement> elements) {
    final mark = view.mark;
    final position = mark.label?.position;
    if (position != null && elements.any((element) => position(element) == LabelPosition.follow)) {
      return const [];
    }

    final valueAxis = coord.visualAxisOf(_valueAxis(view));
    if (mark is IntervalMark || mark is BaseRangeMark) {
      // 柱条沿数值方向移动，区间内的标签仍跟随各自的形状
      if (elements.any((element) {
        final anchor = position?.call(element);
        return element.shape is! RectShape || anchor == LabelPosition.inside || anchor == LabelPosition.center;
      })) {
        return const [];
      }
      return [valueAxis];
    }
    if (mark is LineXMark) {
      return [coord.visualAxisOf(AxisDim.y)];
    }
    if (mark is LineYMark) {
      return [coord.visualAxisOf(AxisDim.x)];
    }
    if (mark is PathMark) {
      return [valueAxis];
    }
    if (mark.markType == MarkType.point) {
      return [valueAxis, valueAxis.transposed];
    }
    return const [];
  }

  AxisDim _valueAxis(MarkView view) {
    final mark = view.mark;
    if (mark is BaseRangeMark && mark.extendX != mark.extendY) {
      return mark.extendX ? AxisDim.x : AxisDim.y;
    }
    final xCategorical = view.scaleOf(mark, Dim.x)?.scaleType.isCategory == true;
    final yCategorical = view.scaleOf(mark, Dim.y)?.scaleType.isCategory == true;
    return yCategorical && !xCategorical ? AxisDim.x : AxisDim.y;
  }
}

/// 保存试排前或最终选中的标签状态，包括引导线和对齐方式
final class _LabelState {
  final Text2 label;
  final Rect bounds;
  final Offset offset;
  final Alignment alignment;
  final LabelStyle style;
  final Angle rotate;
  final Path? line;
  final bool show;

  _LabelState(this.label)
    : bounds = label.labelBounds,
      offset = label.offset,
      alignment = label.alignment,
      style = label.labelStyle,
      rotate = label.rotate,
      line = label.labelLinePath,
      show = label.show;

  bool get hasBounds => show && bounds.isFinite && !bounds.isEmpty;

  bool movesOutside(Rect viewport) {
    final next = label.labelBounds;
    if (!next.isFinite || next.isEmpty) return true;
    // 已经超出绘图区的标签允许向内移动，保留原配置所允许的边距。
    final allowed = viewport.expandToInclude(bounds).inflate(kAccuracy);
    return next.left < allowed.left ||
        next.right > allowed.right ||
        next.top < allowed.top ||
        next.bottom > allowed.bottom;
  }

  void restore() {
    label
      ..show = show
      ..rotate = rotate
      ..update(position: offset, align: alignment, style: style)
      ..updateLabelLine(path: line);
  }
}
