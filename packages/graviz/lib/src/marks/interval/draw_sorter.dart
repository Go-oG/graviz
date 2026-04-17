import 'dart:math';

import 'package:graviz/graviz.dart';

class IntervalDrawSorter extends DrawSorter {
  static const double _eps = 1e-9;

  const IntervalDrawSorter();

  @override
  void sort(MarkView<Mark<dynamic>> view, List<MarkElement> list) {
    if (list.length <= 1) {
      return;
    }

    final xScale = _scaleTypeOf(view.scaleOf(view.mark, Dim.x));
    final yScale = _scaleTypeOf(view.scaleOf(view.mark, Dim.y));
    final sorted = resolve(view.coord, list, xScale, yScale);

    for (var i = 0; i < sorted.length; i++) {
      list[i] = sorted[i];
    }
  }

  ScaleType _scaleTypeOf(Scale? scale) => scale == null ? ScaleType.linear : scale.scaleType;

  static List<MarkElement> resolve(
    CoordView coord,
    List<MarkElement> elements,
    ScaleType xScale,
    ScaleType yScale, {
    bool seriesAscending = true,
  }) {
    final itemList = <_IntervalItem>[];
    final otherItems = <MarkElement>[];
    final isPolar = coord is BasicPolarView;

    for (var i = 0; i < elements.length; i++) {
      final e = elements[i];
      final attr = e.attr;
      if ((isPolar && attr is! NormalizedArcAttr) || (!isPolar && attr is! NormalizedRectAttr)) {
        otherItems.add(e);
        continue;
      }
      int index = i;
      if (e is LeafElement) {
        index = e.datum.index;
      } else if (e is ElementGroup) {
        index = e.elementList.first.datum.index;
      }

      itemList.add(_IntervalItem(element: e, attr: attr!, originIndex: index, seriesIndex: _readSeriesIndex(e)));
    }

    final List<_IntervalItem> orderedIntervals;
    if (isPolar) {
      final xIsAngle = coord.visualAxisOf(AxisDim.x) == AxisDim.angle;
      final angleScale = xIsAngle ? xScale : yScale;
      final radiusScale = xIsAngle ? yScale : xScale;
      orderedIntervals = _resolvePolar(itemList, angleScale, radiusScale, seriesAscending: seriesAscending);
    } else {
      orderedIntervals = _resolveCartesian(itemList, xScale, yScale, seriesAscending: seriesAscending);
    }

    return [...orderedIntervals.map((e) => e.element), ...otherItems];
  }

  static List<_IntervalItem> _resolveCartesian(
    List<_IntervalItem> items,
    ScaleType xScale,
    ScaleType yScale, {
    required bool seriesAscending,
  }) {
    final groups = <_GroupKey, List<_IntervalItem>>{};

    for (final item in items) {
      final rect = item.rect;
      final key = _GroupKey(
        xGroup: xScale.isCategory ? _quantize(rect.xCenter) : null,
        yGroup: yScale.isCategory ? _quantize(rect.yCenter) : null,
      );
      groups.putIfAbsent(key, () => <_IntervalItem>[]).add(item);
    }

    final sortedGroupKeys = groups.keys.toList()..sort();

    final result = <_IntervalItem>[];

    for (final groupKey in sortedGroupKeys) {
      final groupItems = groups[groupKey]!;

      final buckets = <int, List<_IntervalItem>>{};
      for (final item in groupItems) {
        buckets.putIfAbsent(item.seriesIndex, () => <_IntervalItem>[]).add(item);
      }

      final seriesKeys = buckets.keys.toList()
        ..sort(seriesAscending ? (a, b) => a.compareTo(b) : (a, b) => b.compareTo(a));

      for (final series in seriesKeys) {
        final bucket = buckets[series]!;
        bucket.sort((a, b) => _compareCartesianBucket(a, b, xScale, yScale));
        result.addAll(bucket);
      }
    }

    return result;
  }

  static List<_IntervalItem> _resolvePolar(
    List<_IntervalItem> items,
    ScaleType angleScale,
    ScaleType radiusScale, {
    required bool seriesAscending,
  }) {
    final groups = <_GroupKey, List<_IntervalItem>>{};
    for (final item in items) {
      final polar = item.polar;
      final key = _GroupKey(
        yGroup: radiusScale.isCategory ? _quantize(polar.radiusCenter) : null,
        xGroup: angleScale.isCategory ? _quantize(polar.angleCenter) : null,
      );
      groups.putIfAbsent(key, () => <_IntervalItem>[]).add(item);
    }

    final sortedKeys = groups.keys.toList()..sort();

    final result = <_IntervalItem>[];
    for (final groupKey in sortedKeys) {
      final groupItems = groups[groupKey]!;

      final buckets = <int, List<_IntervalItem>>{};
      for (final item in groupItems) {
        buckets.putIfAbsent(item.seriesIndex, () => <_IntervalItem>[]).add(item);
      }

      final seriesKeys = buckets.keys.toList()
        ..sort(seriesAscending ? (a, b) => a.compareTo(b) : (a, b) => b.compareTo(a));

      for (final series in seriesKeys) {
        final bucket = buckets[series]!;
        bucket.sort(_comparePolarBucket);
        result.addAll(bucket);
      }
    }

    return result;
  }

  static int _compareCartesianBucket(_IntervalItem a, _IntervalItem b, ScaleType xScale, ScaleType yScale) {
    final ra = a.rect;
    final rb = b.rect;
    final xOverlap = _overlap1D(ra.x0, ra.x1, rb.x0, rb.x1);
    final yOverlap = _overlap1D(ra.y0, ra.y1, rb.y0, rb.y1);

    // 不重叠时，优先按空间顺序
    if (!xOverlap) {
      final c = _compareAxisOrder(ra.xCenter, rb.xCenter);
      if (c != 0) return c;
    }

    if (!yOverlap) {
      final c = _compareAxisOrder(ra.yCenter, rb.yCenter);
      if (c != 0) return c;
    }

    // 真正二维重叠时：大的先画，小的后画
    if (xOverlap && yOverlap) {
      final c = _compareCartesianOverlapPriority(ra, rb, xScale, yScale);
      if (c != 0) return c;
    }

    // 兜底：按位置，再按输入顺序
    var c = _compareAxisOrder(ra.xCenter, rb.xCenter);
    if (c != 0) return c;

    c = _compareAxisOrder(ra.yCenter, rb.yCenter);
    if (c != 0) return c;

    return a.originIndex.compareTo(b.originIndex);
  }

  static int _compareCartesianOverlapPriority(_RectRange a, _RectRange b, ScaleType xScale, ScaleType yScale) {
    final vertical = _isVerticalIntervalInCartesian(xScale, yScale);
    // 数据方向更大的先画
    double aValue = vertical ? a.height : a.width;
    double bValue = vertical ? b.height : b.width;
    var c = bValue.compareTo(aValue);
    if (c != 0) return c;

    // 面积更大的先画
    c = b.area.compareTo(a.area);
    if (c != 0) return c;

    // 次方向更大的先画
    aValue = vertical ? a.width : a.height;
    bValue = vertical ? b.width : b.height;
    return bValue.compareTo(aValue);
  }

  static int _comparePolarBucket(_IntervalItem a, _IntervalItem b) {
    final pa = a.polar;
    final pb = b.polar;
    final radiusOverlap = _overlap1D(pa.r0, pa.r1, pb.r0, pb.r1);
    final angleOverlap = _overlap1D(pa.a0, pa.a1, pb.a0, pb.a1);

    // 极坐标优先半径
    if (!radiusOverlap) {
      final c = _compareAxisOrder(pa.radiusCenter, pb.radiusCenter);
      if (c != 0) return c;
    }

    if (!angleOverlap) {
      final c = _compareAxisOrder(pa.angleCenter, pb.angleCenter);
      if (c != 0) return c;
    }

    // 真正重叠时：半径跨度大的先画，再面积大的先画，再角度跨度大的先画
    if (radiusOverlap && angleOverlap) {
      var c = pb.radiusSpan.compareTo(pa.radiusSpan);
      if (c != 0) return c;
      c = pb.area.compareTo(pa.area);
      if (c != 0) return c;
      c = pb.angleSpan.compareTo(pa.angleSpan);
      if (c != 0) return c;
    }

    var c = _compareAxisOrder(pa.radiusCenter, pb.radiusCenter);
    if (c != 0) return c;

    c = _compareAxisOrder(pa.angleCenter, pb.angleCenter);
    if (c != 0) return c;

    return a.originIndex.compareTo(b.originIndex);
  }

  static int _readSeriesIndex(MarkElement e) {
    if (e is LeafElement) {
      return e.datum.series?.index ?? 0;
    }
    if (e is ElementGroup) {
      return e.series.index;
    }
    return 0;
  }

  static bool _isVerticalIntervalInCartesian(ScaleType xScale, ScaleType yScale) {
    if (xScale.isCategory && !yScale.isCategory) return true;
    if (!xScale.isCategory && yScale.isCategory) return false;
    return true;
  }

  static bool _overlap1D(num a0, num a1, num b0, num b1) {
    return min(max(a0, a1), max(b0, b1)) > max(min(a0, a1), min(b0, b1)) + _eps;
  }

  static int _compareAxisOrder(num a, num b) {
    if ((a - b).abs() <= _eps) return 0;
    return a.compareTo(b);
  }

  static int _quantize(num value) => (value * 1000000).round();
}

final class _IntervalItem {
  final MarkElement element;
  final LayoutAttr attr;
  final int originIndex;
  final int seriesIndex;

  late final _RectRange rect = _RectRange.fromAttr(attr as NormalizedRectAttr);
  late final _PolarRange polar = _PolarRange.fromAttr(attr as NormalizedArcAttr);

  _IntervalItem({required this.element, required this.attr, required this.originIndex, required this.seriesIndex});
}

final class _GroupKey implements Comparable<_GroupKey> {
  final int? xGroup;
  final int? yGroup;

  const _GroupKey({required this.xGroup, required this.yGroup});

  @override
  int compareTo(_GroupKey other) {
    final xc = _compareNullableInt(xGroup, other.xGroup);
    if (xc != 0) return xc;
    return _compareNullableInt(yGroup, other.yGroup);
  }

  @override
  bool operator ==(Object other) {
    return other is _GroupKey && other.xGroup == xGroup && other.yGroup == yGroup;
  }

  @override
  int get hashCode => Object.hash(xGroup, yGroup);
}

int _compareNullableInt(int? a, int? b) {
  if (a == null && b == null) return 0;
  if (a == null) return -1;
  if (b == null) return 1;
  return a.compareTo(b);
}

final class _RectRange {
  final double x0;
  final double x1;
  final double y0;
  final double y1;

  const _RectRange({required this.x0, required this.x1, required this.y0, required this.y1});

  factory _RectRange.fromAttr(NormalizedRectAttr attr) {
    final left = attr.left;
    final right = attr.right;
    final top = attr.top;
    final bottom = attr.bottom;

    return _RectRange(x0: min(left, right), x1: max(left, right), y0: min(top, bottom), y1: max(top, bottom));
  }

  double get width {
    final v = x1 - x0;
    return v.isFinite ? v.abs() : 0;
  }

  double get height {
    final v = y1 - y0;
    return v.isFinite ? v.abs() : 0;
  }

  double get xCenter => (x0 + x1) / 2.0;

  double get yCenter => (y0 + y1) / 2.0;

  double get area => width * height;
}

final class _PolarRange {
  final double r0;
  final double r1;
  final double a0;
  final double a1;

  const _PolarRange({required this.r0, required this.r1, required this.a0, required this.a1});

  factory _PolarRange.fromAttr(NormalizedArcAttr attr) {
    final innerRadius = attr.innerRadius;
    final outerRadius = attr.outerRadius;
    final startAngle = attr.startAngle;
    final endAngle = attr.endAngle;

    return _PolarRange(
      r0: min(innerRadius, outerRadius),
      r1: max(innerRadius, outerRadius),
      a0: min(startAngle, endAngle),
      a1: max(startAngle, endAngle),
    );
  }

  double get radiusSpan {
    final v = r1 - r0;
    return v.isFinite ? v.abs() : 0;
  }

  double get angleSpan {
    final v = a1 - a0;
    return v.isFinite ? v.abs() : 0;
  }

  double get radiusCenter => (r0 + r1) / 2.0;

  double get angleCenter => (a0 + a1) / 2.0;

  double get area {
    final v = ((r1 * r1) - (r0 * r0)).abs() * angleSpan;
    return v.isFinite ? v : 0;
  }
}
