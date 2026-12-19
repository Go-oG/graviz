import '../graviz_scale.dart';

/// 屏蔽不同尺度实现差异的访问适配器
abstract final class ScaleAdapter {
  ScaleAdapter._();

  /// 将 domain 值映射成位置数值
  static double? mapPosition(Scale scale, Object? value) =>
      scale.mapDomainPosition(value);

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
  static ScaleBand bandAt(BandScale scale, int index) => scale.bandAt(index);

  /// 读取指定位置范围内可见的 band
  static List<ScaleBand> bandsOf(
    Scale scale, [
    double start = 0,
    double end = 1,
  ]) {
    return scale is BandScale ? scale.visibleBands(start, end) : const [];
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
