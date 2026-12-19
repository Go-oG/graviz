import 'dart:math' as math;

import 'package:d_util/d_util.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:graviz_scale/graviz_scale.dart';

/// 所有尺度实现的基础抽象
abstract class Scale<D, R, I> {
  static const double _accuracy = 1e-9;
  List<D> _domain;
  List<R> _range;

  Scale({required Iterable<D> domain, required List<R> range})
    : _domain = List<D>.unmodifiable(domain),
      _range = List<R>.unmodifiable(range);

  List<D> get domain => _domain;
  List<R> get range => _range;

  @protected
  void setDomain(Iterable<D> values) => _domain = List<D>.unmodifiable(values);

  @protected
  void setRange(Iterable<R> values) => _range = List<R>.unmodifiable(values);

  /// 将 domain 值映射到 range 值
  R? map(D x);

  /// 将 range 值反向映射到 domain 值
  I invert(R x);

  void rebuild() {}

  ScaleType get scaleType;

  AxisShowData computeShowData(AxisComputeOption options) {
    final queryRange = options.queryRange(isCategory: scaleType.isCategory);
    final data = _filterAndSortDomains(queryRange);
    return buildAxisResult(
      options,
      queryRange: queryRange,
      ticks: data,
      domains: data,
      bands: bandsBetween(data),
    );
  }

  /// 查询指定位置最近的标签数据
  ScaleData? labelAtPosition(Normalized pos) {
    if (scaleType.isContinuous) {
      return null;
    }
    return nearestMappedDomain(pos.value);
  }

  /// 使用同一组索引数据构建 tick 和 label 结果
  AxisShowData indexedAxisResult(
    AxisComputeOption options, {
    required NormalizedRange queryRange,
    required List<ScaleData> data,
    required List<ScaleBand> bands,
  }) {
    return buildAxisResult(
      options,
      queryRange: queryRange,
      ticks: data,
      domains: data,
      bands: bands,
    );
  }

  /// 将 tick、label 和 band 组装成轴结果
  AxisShowData buildAxisResult(
    AxisComputeOption options, {
    required NormalizedRange queryRange,
    required List<ScaleData> ticks,
    required List<ScaleData> domains,
    required List<ScaleBand> bands,
  }) {
    final unit = this is TimeScale
        ? (this as TimeScale).timeUnit
        : TimeUnit.day;
    final tickInfos = ticks.map((tick) {
      final value = tick.value;
      return AxisTickInfo(
        tick: tick,
        value: value,
        label: options.formatLabel(value, unit),
      );
    }).toList();

    final shared = identical(ticks, domains);
    final labelInfos = List.generate(domains.length, (i) {
      final label = domains[i];
      final text = shared
          ? tickInfos[i].label
          : options.formatLabel(label.value, unit);
      return AxisLabelInfo(scaleData: label, value: label.value, label: text);
    });

    return AxisShowData(
      scaleType: scaleType,
      visibleRange: options.visibleRange,
      queryRange: queryRange,
      ticks: tickInfos,
      labels: labelInfos,
      bands: bands,
      splitLines: tickInfos,
      splitAreas: bands,
    );
  }

  /// 根据连续位置点生成相邻 band
  List<ScaleBand> continuousBands(List<({double value, double pos})> pairs) {
    final sorted = _sortedPairsByPos(pairs);
    return continuousBandsFromSorted(sorted);
  }

  /// 根据已按位置排序的位置点生成相邻 band
  List<ScaleBand> continuousBandsFromSorted(
    List<({double value, double pos})> pairs,
  ) {
    if (pairs.length < 2) {
      return const [];
    }
    final bands = <ScaleBand>[];
    final bandCount = pairs.length - 1;
    for (var i = 0; i < bandCount; i++) {
      final start = math.min(pairs[i].pos, pairs[i + 1].pos);
      final end = math.max(pairs[i].pos, pairs[i + 1].pos);
      bands.add(
        ScaleBand(index: i, allBandCount: bandCount, start: start, end: end),
      );
    }
    return bands;
  }

  /// 根据尺度数据点生成相邻 band
  List<ScaleBand> bandsBetween(List<ScaleData> data) {
    final count = data.length;
    if (count < 2) return const [];
    var isSorted = true;
    for (var i = 1; i < count; i++) {
      if (data[i].pos.value < data[i - 1].pos.value) {
        isSorted = false;
        break;
      }
    }
    if (isSorted) {
      final bandCount = count - 1;
      return List<ScaleBand>.generate(
        bandCount,
        (i) => ScaleBand(
          index: i,
          allBandCount: bandCount,
          start: data[i].pos.value,
          end: data[i + 1].pos.value,
        ),
        growable: false,
      );
    }
    final positions = [for (final item in data) item.pos.value]..sort();
    return _bandsFromPositions(positions);
  }

  /// 按位置排序并去除重复位置
  List<({double value, double pos})> uniqueByPos(
    List<({double value, double pos})> pairs,
  ) {
    final sorted = _sortedPairsByPos(pairs);
    return uniqueSortedByPos(sorted);
  }

  /// 按已排序位置去除重复位置
  List<({double value, double pos})> uniqueSortedByPos(
    List<({double value, double pos})> pairs,
  ) {
    final result = <({double value, double pos})>[];
    for (final pair in pairs) {
      if (result.isEmpty || (result.last.pos - pair.pos).abs() > _accuracy) {
        result.add(pair);
      }
    }
    return result;
  }

  /// 判断位置是否接近指定范围
  bool isNearRange(double value, NormalizedRange range) {
    return value >= range.begin.value - _accuracy &&
        value <= range.end.value + _accuracy;
  }

  /// 修正浮点运算产生的尾差
  double fixFloatingError(double value) =>
      ScaleUtils.prettyNumber(value).toDouble();

  double? mapDomainPosition(Object? value) {
    if (value is! D) return null;
    final result = map(value);
    return result is num ? result.toDouble() : null;
  }

  /// 查询离指定位置最近的已映射 domain
  ScaleData? nearestMappedDomain(double pos) {
    var nearestIndex = -1;
    var nearestMapped = 0.0;
    var nearestDistance = double.infinity;
    final domains = domain;
    for (var index = 0; index < domains.length; index++) {
      final mapped = mapDomainPosition(domains[index]);
      if (mapped == null) continue;
      final distance = (mapped - pos).abs();
      if (distance < nearestDistance) {
        nearestDistance = distance;
        nearestIndex = index;
        nearestMapped = mapped;
      }
    }
    if (nearestIndex < 0) return null;
    return ScaleData(
      index: nearestIndex,
      allIndex: domains.length,
      pos: Normalized(nearestMapped.clamp(0.0, 1.0)),
      band: null,
      value: domains[nearestIndex],
    );
  }

  /// 过滤并排序落在查询范围内的 domain 数据
  List<ScaleData> _filterAndSortDomains(NormalizedRange queryRange) {
    final result = <ScaleData>[];
    final domains = domain;
    for (var index = 0; index < domains.length; index++) {
      final value = domains[index];
      final pos = mapDomainPosition(value);
      if (pos == null || !isNearRange(pos, queryRange)) {
        continue;
      }
      result.add(
        ScaleData(
          index: index,
          allIndex: domains.length,
          pos: Normalized(pos.clamp(0.0, 1.0)),
          value: value,
        ),
      );
    }
    result.sort((a, b) => a.pos.value.compareTo(b.pos.value));
    return result;
  }

  /// 按位置对数值位置对排序
  List<({double value, double pos})> _sortedPairsByPos(
    List<({double value, double pos})> pairs,
  ) {
    return pairs.toList()..sort((a, b) => a.pos.compareTo(b.pos));
  }

  /// 根据有序位置构造 band 列表
  List<ScaleBand> _bandsFromPositions(List<double> positions) {
    if (positions.length < 2) {
      return const [];
    }

    final bands = <ScaleBand>[];
    final bandCount = positions.length - 1;
    for (var i = 0; i < bandCount; i++) {
      final start = math.min(positions[i], positions[i + 1]);
      final end = math.max(positions[i], positions[i + 1]);
      bands.add(
        ScaleBand(index: i, allBandCount: bandCount, start: start, end: end),
      );
    }
    return bands;
  }
}

abstract class TickScale<D, R, I> extends Scale<D, R, I> {
  TickMethod tickMethod;
  TickMethod niceTickMethod;

  TickScale({
    required super.domain,
    required super.range,
    required this.tickMethod,
    required this.niceTickMethod,
  });

  List<D> getTicks();
}

/// 按索引查询 tick 和 label 数据的接口
abstract interface class ScaleIndexQuery {
  /// 返回指定索引处的 tick 数据
  ScaleData tickAt(int index);

  /// 返回指定索引处的 label 数据
  ScaleData labelAt(int index);
}

String _defaultAxisLabelFormatter(Object? value, TimeUnit unit) {
  return value.toString();
}

@immutable
final class AxisComputeOption extends Equatable {
  final NormalizedRange visibleRange;
  final int splitCount;
  final double? minInterval;
  final double? maxInterval;
  final double? interval;
  final bool includeBuffer;
  final LabelFormatter formatLabel;

  const AxisComputeOption({
    required this.visibleRange,
    this.splitCount = 5,
    this.minInterval,
    this.maxInterval,
    this.interval,
    this.includeBuffer = true,
    this.formatLabel = _defaultAxisLabelFormatter,
  });

  /// 返回有效的期望分割数量
  int get effectiveSplitCount => splitCount <= 0 ? 5 : splitCount;

  /// 加入缓冲范围时，保持可见部分原有的刻度密度。
  int splitCountFor(NormalizedRange query) {
    final visible = visibleRange.range;
    return visible > 0
        ? math.max(1, (effectiveSplitCount * query.range / visible).round())
        : effectiveSplitCount;
  }

  /// 根据可见范围和尺度类型计算查询范围
  NormalizedRange queryRange({required bool isCategory}) {
    if (isCategory || !includeBuffer) {
      return visibleRange;
    }
    final span = (visibleRange.end.value - visibleRange.begin.value).abs();
    final pad = span / math.max(1, effectiveSplitCount);
    return NormalizedRange.of(
      (visibleRange.begin.value - pad).clamp(0.0, 1.0),
      (visibleRange.end.value + pad).clamp(0.0, 1.0),
    );
  }

  @override
  List<Object?> get props => [
    visibleRange,
    splitCount,
    minInterval,
    maxInterval,
    interval,
    includeBuffer,
    formatLabel,
  ];
}

/// 一次轴计算输出的 tick、label、band 和分割数据
@immutable
final class AxisShowData extends Equatable {
  final ScaleType scaleType;

  /// 轴内容当前可见的归一化范围
  final NormalizedRange visibleRange;

  /// 实际查询使用的归一化范围，可能包含可见范围外的缓冲
  final NormalizedRange queryRange;

  final List<AxisTickInfo> ticks;

  final List<AxisLabelInfo> labels;

  final List<ScaleBand> bands;

  final List<AxisTickInfo> splitLines;

  final List<ScaleBand> splitAreas;

  const AxisShowData({
    required this.scaleType,
    required this.visibleRange,
    required this.queryRange,
    required this.ticks,
    required this.labels,
    required this.bands,
    required this.splitLines,
    required this.splitAreas,
  });

  @override
  List<Object?> get props => [
    scaleType,
    visibleRange,
    queryRange,
    ticks,
    labels,
    bands,
    splitLines,
    splitAreas,
  ];
}

@immutable
final class AxisTickInfo {
  final ScaleData tick;
  final Object? value;
  final String label;

  const AxisTickInfo({
    required this.tick,
    required this.value,
    required this.label,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AxisTickInfo &&
          runtimeType == other.runtimeType &&
          tick == other.tick &&
          value == other.value &&
          label == other.label;

  @override
  int get hashCode => Object.hash(tick, value, label);
}

@immutable
final class AxisLabelInfo {
  final ScaleData scaleData;
  final Object? value;
  final String label;

  const AxisLabelInfo({
    required this.scaleData,
    required this.value,
    required this.label,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AxisLabelInfo &&
          runtimeType == other.runtimeType &&
          scaleData == other.scaleData &&
          value == other.value &&
          label == other.label;

  @override
  int get hashCode => Object.hash(scaleData, value, label);

  @override
  String toString() {
    return 'AxisLabelInfo{\nscaleData: $scaleData\nlabel: $label\nvalue: $value}';
  }
}

/// 轴或尺度上的一个带状区间
@immutable
class ScaleBand {
  final int index;
  final int allBandCount;
  final Normalized start;
  final Normalized end;

  /// 当前Band左右两侧内部间距之和
  /// 即：实际可用宽度 + innerPadding == step 宽度
  final double innerPadding;

  /// 是否为outerPadding部分
  final bool isPadding;

  ScaleBand({
    required this.index,
    required this.allBandCount,
    required double start,
    required double end,
    this.innerPadding = 0,
    this.isPadding = false,
  }) : start = Normalized(start),
       end = Normalized(end) {
    checkArgs(allBandCount >= 0, 'allBandCount must >= 0');
    checkArgs(innerPadding >= 0, 'innerPadding must >= 0');
  }

  /// band 的宽度
  double get range => end - start;

  /// band 的中心位置
  Normalized get center => (start + end) / 2;

  /// 整个step宽度 = band.range + innerPadding
  double get stepRange => range + innerPadding;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScaleBand &&
          runtimeType == other.runtimeType &&
          index == other.index &&
          allBandCount == other.allBandCount &&
          start == other.start &&
          end == other.end &&
          innerPadding == other.innerPadding &&
          isPadding == other.isPadding;

  @override
  int get hashCode =>
      Object.hash(index, allBandCount, start, end, innerPadding, isPadding);

  @override
  String toString() {
    return 'ScaleBand{'
        'index: $index,'
        ' allBandCount: $allBandCount,'
        ' start: $start,'
        ' end: $end,'
        ' innerPadding: $innerPadding,'
        ' isPadding: $isPadding'
        '}';
  }
}

/// 尺度映射后用于轴和图形布局的数据点
@immutable
class ScaleData {
  final int index;
  final int allIndex;
  final Normalized pos;
  final ScaleBand? band;
  final Object? value;

  const ScaleData({
    required this.index,
    required this.allIndex,
    required this.pos,
    this.band,
    this.value,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScaleData &&
          runtimeType == other.runtimeType &&
          index == other.index &&
          allIndex == other.allIndex &&
          pos == other.pos &&
          band == other.band &&
          value == other.value;

  @override
  int get hashCode => Object.hash(index, allIndex, pos, band, value);

  @override
  String toString() {
    return 'ScaleData{index: $index, allIndex: $allIndex, pos: $pos, band: $band, value: $value}';
  }
}
