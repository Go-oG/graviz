import 'dart:math' as math;

import 'package:d_util/d_util.dart' hide asNum;
import 'package:graviz_scale/graviz_scale.dart';

/// 将离散分类映射到连续带状区间的尺度
class BandScale<D> extends OrdinalScale<D, num> {
  final LabelAlign labelAlign;
  final BandMode axisMode;

  num align;
  bool round;
  num paddingInner;
  num paddingOuter;
  num padding;
  List<num> flex;

  late List<num> adjustedRange;
  Object? _valueBandWidth;
  Object? _valueStep;

  BandScale({
    required super.domain,
    super.range = const [0, 1],
    this.labelAlign = LabelAlign.center,
    this.axisMode = BandMode.cc,
    this.align = 0.5,
    this.round = false,
    this.paddingInner = 0,
    this.paddingOuter = 0,
    this.padding = 0,
    this.flex = const [],
    super.compare,
    Object? unknown,
  }) : super(unknown: unknown ?? defaultUnknown) {
    _rescale();
  }

  /// 获取指定 domain 值对应的步长
  num getStep([Object? x]) {
    if (_valueStep == null) return 1;
    if (_valueStep is num) return _valueStep as num;
    final m = _valueStep as Map<String, num>;
    return x == null ? m.values.first : m[OrdinalScale.keyOf(x)] ?? 1;
  }

  /// 获取指定 domain 值对应的 band 宽度
  num getBandWidth([Object? x]) {
    if (_valueBandWidth == null) return 1;
    if (_valueBandWidth is num) return _valueBandWidth as num;
    final m = _valueBandWidth as Map<String, num>;
    return x == null ? m.values.first : m[OrdinalScale.keyOf(x)] ?? 1;
  }

  /// 获取指定 domain 值的索引
  int indexOfDomain(Object? x) {
    if (domainIndexMap.isEmpty) {
      for (var i = 0; i < domain.length; i += 1) {
        domainIndexMap.putIfAbsent(OrdinalScale.keyOf(domain[i]), () => i);
      }
    }
    return domainIndexMap[OrdinalScale.keyOf(x)] ?? -1;
  }

  /// 获取经过 padding 和 flex 调整后的 range
  @override
  List<num> getRange() => adjustedRange;

  /// 获取实际使用的内部间距比例
  num getPaddingInner() => padding > 0 ? padding : paddingInner;

  /// 获取实际使用的外部间距比例
  num getPaddingOuter() => padding > 0 ? padding : paddingOuter;

  /// 根据当前配置重新计算 band 布局
  void _rescale() {
    final state = _computeBandState(
      domain: domain,
      range: range.cast<num>(),
      round: round,
      flex: flex,
      paddingInner: getPaddingInner(),
      paddingOuter: getPaddingOuter(),
      align: align,
    );
    _valueStep = state.valueStep;
    _valueBandWidth = state.valueBandWidth;
    adjustedRange = state.adjustedRange;
    domainIndexMap.clear();
    rangeIndexMap.clear();
  }

  /// domain 被隐式扩展后重新计算 band 布局
  @override
  void didExtendDomain(D value) => _rescale();

  @override
  void update({
    List<D>? domain,
    List<num>? range,
    Object? unknown,
    Comparator<D>? compare,
    num? align,
    bool? round,
    num? paddingInner,
    num? paddingOuter,
    num? padding,
    List<num>? flex,
  }) {
    super.update(domain: domain, range: range, unknown: unknown, compare: compare);
    if (align != null) this.align = align;
    if (round != null) this.round = round;
    if (paddingInner != null) this.paddingInner = paddingInner;
    if (paddingOuter != null) this.paddingOuter = paddingOuter;
    if (padding != null) this.padding = padding;
    if (flex != null) this.flex = flex;
    _rescale();
  }

  @override
  AxisShowData computeShowData(AxisComputeOption options) {
    final queryRange = options.visibleRange;
    final visibleBands = ScaleAdapter.bandsOf(this, queryRange.begin, queryRange.end);
    if (axisMode == BandMode.cb) {
      return _calculateCenterBoundaryAxis(options, queryRange, visibleBands);
    }
    if (axisMode == BandMode.bb) {
      return _calculateBoundaryAxis(options, queryRange, visibleBands);
    }

    final data = <ScaleData>[];
    for (final band in visibleBands) {
      final index = band.index;
      if (index < 0 || index >= domain.length) continue;
      data.add(ScaleData(index: index, allIndex: domain.length, pos: band.center, band: band, value: domain[index]));
    }

    return indexedAxisResult(options, queryRange: queryRange, data: data, bands: visibleBands);
  }

  @override
  ScaleData? labelAtPosition(Normalized pos) {
    if (domain.isEmpty) {
      return null;
    }
    final value = invert(pos.value);
    final band = ScaleAdapter.bandOf(this, value);
    final index = band == null ? domain.indexWhere((e) => value == e) : band.index;
    if (index < 0) {
      return null;
    }
    final mappedPos = mapDomainPosition(value);
    final labelPos = axisMode == BandMode.bb
        ? Normalized(mappedPos?.clamp(0.0, 1.0) ?? pos.value)
        : band?.center ?? Normalized(mappedPos?.clamp(0.0, 1.0) ?? pos.value);
    return ScaleData(index: index, allIndex: domain.length, pos: labelPos, band: band, value: value);
  }

  /// 计算标签在中心、刻度在边界的轴结果
  AxisShowData _calculateCenterBoundaryAxis(
    AxisComputeOption options,
    NormalizedRange queryRange,
    List<ScaleBand> visibleBands,
  ) {
    final labels = <ScaleData>[];
    for (final band in visibleBands) {
      final index = band.index;
      if (index < 0 || index >= domain.length) continue;
      labels.add(ScaleData(index: index, allIndex: domain.length, pos: band.center, band: band, value: domain[index]));
    }

    final ticks = <ScaleData>[];
    final boundaries = _visibleBandBoundaries(queryRange);
    for (final item in boundaries) {
      final band = item.index < domain.length ? ScaleAdapter.bandAt(this, item.index) : null;
      final value = item.index < domain.length ? domain[item.index] : null;
      ticks.add(
        ScaleData(index: item.index, allIndex: domain.length + 1, pos: Normalized(item.pos), band: band, value: value),
      );
    }

    return buildAxisResult(options, queryRange: queryRange, ticks: ticks, domains: labels, bands: visibleBands);
  }

  /// 计算标签和刻度都在边界的轴结果
  AxisShowData _calculateBoundaryAxis(
    AxisComputeOption options,
    NormalizedRange queryRange,
    List<ScaleBand> visibleBands,
  ) {
    final data = <ScaleData>[];
    for (var index = 0; index < domain.length; index++) {
      final pos = mapDomainPosition(domain[index]);
      if (pos == null || !isNearRange(pos, queryRange)) continue;
      data.add(
        ScaleData(
          index: index,
          allIndex: domain.length,
          pos: Normalized(pos.clamp(0.0, 1.0)),
          band: index < domain.length ? ScaleAdapter.bandAt(this, index) : null,
          value: domain[index],
        ),
      );
    }

    return buildAxisResult(options, queryRange: queryRange, ticks: data, domains: data, bands: visibleBands);
  }

  /// 收集查询范围内可见的 band 边界
  List<({int index, double pos})> _visibleBandBoundaries(NormalizedRange queryRange) {
    if (domain.isEmpty) return const [];
    final positions = getRange();
    final result = <({int index, double pos})>[];
    for (var index = 0; index < domain.length; index++) {
      final pos = positions[index].toDouble();
      if (isNearRange(pos, queryRange)) {
        result.add((index: index, pos: pos));
      }
    }
    final lastIndex = domain.length - 1;
    final last = positions[lastIndex].toDouble() + getBandWidth(domain[lastIndex]).toDouble();
    if (isNearRange(last, queryRange)) {
      result.add((index: domain.length, pos: last));
    }
    return result;
  }

  /// 复制当前尺度并覆盖部分配置
  BandScale<D> copyWith({
    List<D>? domain,
    List<num>? range,
    Object? unknown,
    LabelAlign? labelAlign,
    BandMode? axisMode,
    num? align,
    bool? round,
    num? paddingInner,
    num? paddingOuter,
    num? padding,
    List<num>? flex,
  }) {
    return BandScale<D>(
      labelAlign: labelAlign ?? this.labelAlign,
      axisMode: axisMode ?? this.axisMode,
      align: align ?? this.align,
      round: round ?? this.round,
      paddingInner: paddingInner ?? this.paddingInner,
      paddingOuter: paddingOuter ?? this.paddingOuter,
      padding: padding ?? this.padding,
      flex: flex ?? this.flex,
      domain: domain ?? this.domain,
      range: range ?? this.range.cast<num>(),
      unknown: unknown ?? this.unknown,
      compare: compare,
    );
  }

  @override
  ScaleType get scaleType => ScaleType.band;
}

/// Band 轴的 band、label、tick 位置语义
enum BandMode {
  /// domain 表示分类项，band、label、tick 都按分类中心对齐
  cc,

  /// domain 表示分类项，label 位于 band 中心，tick 位于 band 边界
  cb,

  /// domain 表示边界点，label 和 tick 位于边界点，band 由相邻边界组成
  bb,
}

class _BandState {
  final Object? valueBandWidth;
  final Object? valueStep;
  final List<num> adjustedRange;

  const _BandState(this.valueBandWidth, this.valueStep, this.adjustedRange);
}

/// 将 flex 权重按最小权重归一化
List<num> _normalizeFlex(List<num> array) {
  final min = array.fold<num>(double.infinity, math.min);
  return min == double.infinity ? [] : array.map((d) => d / min).toList();
}

/// 将 flex 权重扩展或裁剪到指定数量
List<num> _spliceFlex(List<num> array, int n) {
  final diff = n - array.length;
  if (diff > 0) return [...array, ...List<num>.filled(diff, 1)];
  if (diff < 0) return array.sublist(0, n);
  return array;
}

/// 根据 domain、range 和 padding 计算 band 起点、宽度和步长
_BandState _computeBandState<D>({
  required List<D> domain,
  required List<num> range,
  required num paddingInner,
  required num paddingOuter,
  required bool round,
  required num align,
  List<num>? flex,
}) {
  final n = domain.length;
  if (n == 0) return const _BandState(null, null, []);
  if (flex != null && flex.isNotEmpty) {
    final f = _spliceFlex(flex, n);
    final start = range[0];
    final end = range[1];
    final width = end - start;
    final ratio = (2 / n) * paddingOuter + 1 - (1 / n) * paddingInner;
    final stepSum = width / ratio;
    final pi = stepSum * paddingInner / n;
    final bandWidthSum = stepSum - n * pi;
    final normalizedFlex = _normalizeFlex(f);
    final flexSum = normalizedFlex.fold<num>(0, (sum, value) => sum + value);
    final minBandWidth = bandWidthSum / flexSum;
    final valueBandWidth = <String, num>{};
    final valueStep = <String, num>{};
    for (var i = 0; i < n; i += 1) {
      final bandWidth = normalizedFlex[i] * minBandWidth;
      valueBandWidth[OrdinalScale.keyOf(domain[i])] = round ? bandWidth.floor() : bandWidth;
      valueStep[OrdinalScale.keyOf(domain[i])] = round ? (bandWidth + pi).floor() : bandWidth + pi;
    }
    final finalStepSum = valueStep.values.fold<num>(0, (sum, value) => sum + value);
    final outerPaddingSum = width - (finalStepSum - (finalStepSum / n) * paddingInner);
    final bandStart = start + outerPaddingSum * align;
    var prev = round ? bandStart.round() : bandStart;
    final adjustedRange = <num>[];
    for (var i = 0; i < n; i += 1) {
      adjustedRange.add(ScaleUtils.round12(prev));
      prev += valueStep[OrdinalScale.keyOf(domain[i])]!;
    }
    return _BandState(valueBandWidth, valueStep, adjustedRange);
  }
  var rangeStart = range[0];
  final rangeEnd = range[1];
  final deltaRange = rangeEnd - rangeStart;
  num step = deltaRange / math.max(1, paddingOuter * 2 + n - paddingInner);
  if (round) step = step.floor();
  rangeStart += (deltaRange - step * (n - paddingInner)) * align;
  num bandWidth = step * (1 - paddingInner);
  if (round) {
    rangeStart = rangeStart.round();
    bandWidth = bandWidth.round();
  }
  final adjustedRange = List<num>.generate(n, (i) => rangeStart + i * step);
  return _BandState(bandWidth, step, adjustedRange);
}
