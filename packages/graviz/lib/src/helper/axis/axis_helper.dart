import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

typedef _LabelInterval = ({int index, double start, double end, int weight});

abstract class AxisHelper {
  AxisHelper._();

  /// 选择互不重叠的标签，返回其输入下标权重应为正数
  /// 同行或同列的标签使用 O(n log n) 带权区间调度，其他布局按权重进行二维碰撞检测
  static Set<int> selectLabelIndexes(List<({Rect bounds, int weight})> labels, AxisDim axisDim) {
    final selected = <int>{};
    final intervals = <_LabelInterval>[];
    final horizontal = axisDim.isX;
    var crossStart = double.negativeInfinity;
    var crossEnd = double.infinity;
    for (final (index, label) in labels.indexed) {
      final bounds = label.bounds;
      if (bounds.isEmpty || !bounds.isFinite) {
        selected.add(index);
        continue;
      }

      crossStart = math.max(crossStart, horizontal ? bounds.top : bounds.left);
      crossEnd = math.min(crossEnd, horizontal ? bounds.bottom : bounds.right);
      intervals.add((
        index: index,
        start: horizontal ? bounds.left : bounds.top,
        end: horizontal ? bounds.right : bounds.bottom,
        weight: label.weight,
      ));
    }

    // 只有垂直于轴的投影共用正宽度区间，才可用轴向投影等价判断矩形碰撞
    if (crossStart < crossEnd) {
      _selectWeightedIntervals(intervals, selected);
    } else {
      _selectLabelRectangles(labels, intervals.map((interval) => interval.index).toList(), selected);
    }
    return selected;
  }

  static void _selectWeightedIntervals(List<_LabelInterval> intervals, Set<int> selected) {
    intervals.sort((a, b) {
      final end = a.end.compareTo(b.end);
      return end != 0 ? end : a.index.compareTo(b.index);
    });

    // best[i] 表示前 i 个区间的最大总权重，takeFrom[i] 记录选中区间 i 时可衔接的前缀长度
    final best = List<int>.filled(intervals.length + 1, 0);
    final takeFrom = List<int>.filled(intervals.length, -1);
    for (final (index, interval) in intervals.indexed) {
      var low = 0;
      var high = index;
      while (low < high) {
        final mid = (low + high) ~/ 2;
        if (intervals[mid].end <= interval.start) {
          low = mid + 1;
        } else {
          high = mid;
        }
      }

      final takeWeight = interval.weight + best[low];
      final skipWeight = best[index];
      if (takeWeight > skipWeight) {
        best[index + 1] = takeWeight;
        takeFrom[index] = low;
      } else {
        best[index + 1] = skipWeight;
      }
    }

    var remaining = intervals.length;
    while (remaining > 0) {
      final index = remaining - 1;
      final previous = takeFrom[index];
      if (previous >= 0) {
        selected.add(intervals[index].index);
        remaining = previous;
      } else {
        remaining = index;
      }
    }
  }

  static void _selectLabelRectangles(List<({Rect bounds, int weight})> labels, List<int> indexes, Set<int> selected) {
    indexes.sort((a, b) {
      final weight = labels[b].weight.compareTo(labels[a].weight);
      return weight != 0 ? weight : a.compareTo(b);
    });
    final placed = RTree<Rect>((rect) => rect, maxEntries: 16);
    for (final index in indexes) {
      final bounds = labels[index].bounds;
      if (placed.searchSingle(bounds, (rect) => rect.overlaps(bounds)) == null) {
        placed.add(bounds);
        selected.add(index);
      }
    }
  }

  static String formatLabel(AxisSpec? axisSpec, Object? value, {TimeUnit unit = TimeUnit.day}) {
    final ff = axisSpec?.label?.formatter;
    if (ff != null && value != null) {
      final s = ff(value);
      if (s != null) {
        return s;
      }
    }
    return _defaultFormatLabel(value, unit: unit);
  }

  static String _defaultFormatLabel(Object? value, {required TimeUnit unit}) {
    if (value is String) {
      return value.toString();
    }
    if (value is DateTime) {
      return TimeFormatter(timeUnit: unit).format(value);
    }
    return const ObjectFormatter().format(value);
  }

  static int splitCount(ScaleSpec scaleSpec) => scaleSpec.splitCount <= 0 ? 5 : scaleSpec.splitCount;

  static AxisShowData calculate(
    Scale scale,
    AxisSpec? axisSpec,
    ScaleSpec scaleSpec,
    NormalizedRange visibleRange, {
    bool includeBuffer = true,
    double projectedZoom = 1,
  }) {
    final count = splitCount(scaleSpec);
    // 投影缩放仍需覆盖整个角度或半径范围，限制极端放大时的离屏刻度数量。
    final target = projectedZoom > 1 ? math.max(count, math.min(512, (count * projectedZoom).round())) : count;
    final options = AxisComputeOption(
      visibleRange: visibleRange,
      splitCount: target,
      minInterval: scaleSpec.minInterval,
      maxInterval: scaleSpec.maxInterval,
      interval: scaleSpec.interval,
      includeBuffer: includeBuffer,
      formatLabel: (value, unit) => formatLabel(axisSpec, value, unit: unit),
    );
    final constrained =
        scale is ContinuousScale<num, num> &&
        (options.interval != null || options.minInterval != null || options.maxInterval != null);
    if (scale is ContinuousScale<dynamic, num> &&
        (visibleRange != NormalizedRange.full || target != count || constrained)) {
      final result = ContinuousAxis.calculate(scale, axisSpec, options);
      if (result != null) return result;
    }
    return scale.computeShowData(options);
  }

  static AxisShowData calculateDomains(
    Scale scale, {
    required AxisSpec? axisSpec,
    required ScaleSpec scaleSpec,
    required NormalizedRange visibleRange,
    bool includeBuffer = true,
  }) {
    return calculate(scale, axisSpec, scaleSpec, visibleRange, includeBuffer: includeBuffer);
  }
}
