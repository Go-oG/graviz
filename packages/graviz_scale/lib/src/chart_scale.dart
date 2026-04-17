import 'dart:math' as math;

import 'package:d_util/d_util.dart' hide asNum;
import 'package:flutter/foundation.dart';

import '../graviz_scale.dart';

/// 屏蔽不同尺度实现差异的访问适配器
abstract final class ScaleAdapter {
  ScaleAdapter._();

  /// 将 domain 值映射成位置数值
  static double? mapPosition(Scale scale, Object? value) {
    if (scale is BandScale) {
      final index = scale.indexOfDomain(value);
      if (index < 0) return null;
      if (bandModeOf(scale) == BandMode.bb) {
        return _boundaryPositionAt(scale, index);
      }
      return bandAt(scale, index).center.value;
    }
    dynamic mapped;
    try {
      mapped = scale.map(value);
    } catch (e, s) {
      debugPrint("value: $value 映射失败，scale:$scale");
      debugPrintStack(stackTrace: s, maxFrames: 8);
    }

    if (mapped is Normalized) return mapped.value;
    if (mapped is num) return mapped.toDouble();
    return null;
  }

  /// 获取 band 轴的位置语义
  static BandMode bandModeOf(Scale scale) {
    if (scale is BandScale) {
      return scale.axisMode;
    }
    return BandMode.cc;
  }

  /// 判断数值是否落在尺度 domain 范围内
  static bool containsDomain(Scale scale, num value) {
    if (scale.domain.isEmpty) return false;
    num minValue = double.infinity;
    num maxValue = double.negativeInfinity;
    for (final item in scale.domain) {
      final numValue = asNum(item);
      if (numValue < minValue) minValue = numValue;
      if (numValue > maxValue) maxValue = numValue;
    }
    return value >= minValue && value <= maxValue;
  }

  /// 读取 domain 的最小数值
  static num domainMin(Scale scale) {
    num result = double.infinity;
    for (final item in scale.domain) {
      final numValue = asNum(item);
      if (numValue < result) result = numValue;
    }
    return result;
  }

  /// 读取 domain 的最大数值
  static num domainMax(Scale scale) {
    num result = double.negativeInfinity;
    for (final item in scale.domain) {
      final numValue = asNum(item);
      if (numValue > result) result = numValue;
    }
    return result;
  }

  /// 按 domain 值读取所属 band
  static ScaleBand? bandOf(Scale scale, Object? value) {
    if (scale is! BandScale) return null;
    final index = scale.indexOfDomain(value);
    if (index < 0 || index >= scale.domain.length) return null;
    if (bandModeOf(scale) == BandMode.bb && index >= scale.domain.length - 1) {
      return null;
    }
    return bandAt(scale, index);
  }

  /// 按索引读取 band 几何信息
  static ScaleBand bandAt(BandScale scale, int index) {
    if (bandModeOf(scale) == BandMode.bb) {
      final start = _boundaryPositionAt(scale, index);
      final end = _boundaryPositionAt(scale, index + 1);
      return ScaleBand(
        index: index,
        allBandCount: math.max(0, scale.domain.length - 1),
        start: math.min(start, end),
        end: math.max(start, end),
      );
    }
    final start = scale.getRange()[index].toDouble();
    final width = scale.getBandWidth(scale.domain[index]).toDouble();
    final step = scale.getStep(scale.domain[index]).toDouble();
    return ScaleBand(
      index: index,
      allBandCount: scale.domain.length,
      start: math.min(start, start + width),
      end: math.max(start, start + width),
      innerPadding: math.max(0, step.abs() - width.abs()),
    );
  }

  /// 读取指定位置范围内可见的 band
  static List<ScaleBand> bandsOf(Scale scale, [double start = 0, double end = 1]) {
    if (scale is! BandScale || scale.domain.isEmpty) return const [];
    final minValue = math.min(start, end);
    final maxValue = math.max(start, end);
    final mode = bandModeOf(scale);
    final count = mode == BandMode.bb ? math.max(0, scale.domain.length - 1) : scale.domain.length;
    if (count == 0) return const [];

    // 大 domain 时二分定位可见区间，避免为视口外的前缀逐个构造 ScaleBand
    if (count > 64 && scale.flex.isEmpty && scale.range.first <= scale.range.last) {
      final first = _firstBandEndingAtOrAfter(scale, mode, count, minValue);
      if (first >= count) return const [];
      final last = _lastBandStartingAtOrBefore(scale, mode, count, maxValue);
      if (last < first) return const [];
      final result = <ScaleBand>[];
      for (var i = first; i <= last; i++) {
        result.add(bandAt(scale, i));
      }
      return result;
    }

    final result = <ScaleBand>[];
    var firstVisible = false;
    for (var i = 0; i < count; i++) {
      final band = bandAt(scale, i);
      if (band.end.value >= minValue && band.start.value <= maxValue) {
        result.add(band);
        firstVisible = true;
      } else if (firstVisible && band.start.value > maxValue && band.end.value > maxValue) {
        break;
      }
    }
    return result;
  }

  /// 第一个 end >= value 的 band 索引（range 升序且无 flex 时 end 单调不减）
  static int _firstBandEndingAtOrAfter(BandScale scale, BandMode mode, int count, double value) {
    var low = 0;
    var high = count;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (_bandEndAt(scale, mode, mid) >= value) {
        high = mid;
      } else {
        low = mid + 1;
      }
    }
    return low;
  }

  /// 最后一个 start <= value 的 band 索引（range 升序且无 flex 时 start 单调不减）
  static int _lastBandStartingAtOrBefore(BandScale scale, BandMode mode, int count, double value) {
    var low = 0;
    var high = count;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (_bandStartAt(scale, mode, mid) <= value) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low - 1;
  }

  static double _bandStartAt(BandScale scale, BandMode mode, int index) {
    if (mode == BandMode.bb) {
      return _boundaryPositionAt(scale, index);
    }
    return scale.getRange()[index].toDouble();
  }

  static double _bandEndAt(BandScale scale, BandMode mode, int index) {
    if (mode == BandMode.bb) {
      return _boundaryPositionAt(scale, index + 1);
    }
    return scale.getRange()[index].toDouble() + scale.getBandWidth(scale.domain[index]).toDouble();
  }

  /// 计算边界型 band 的边界位置
  static double _boundaryPositionAt(BandScale scale, int index) {
    final rangeMin = scale.range.first.toDouble();
    final rangeMax = scale.range.last.toDouble();
    final count = scale.domain.length;
    if (count <= 1) return ((rangeMin + rangeMax) / 2).clamp(0.0, 1.0);
    final totalWeight = math.max(1, count - 1) + scale.paddingOuter * 2;
    final unit = (rangeMax - rangeMin) / totalWeight;
    return rangeMin + scale.paddingOuter * unit + unit * index;
  }

  static Scale copyBandWith(
    BandScale scale, {
    Iterable<Object>? domains,
    double? innerPadding,
    double? outerPadding,
    LabelAlign? labelAlign,
    BandMode? axisMode,
    List<num>? flex,
  }) {
    return scale.copyWith(
      domain: domains?.toList(),
      paddingInner: innerPadding,
      paddingOuter: outerPadding,
      labelAlign: labelAlign,
      axisMode: axisMode,
      flex: flex,
    );
  }
}
