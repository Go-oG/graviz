import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart' show internal;
import 'package:graviz/graviz.dart';

const _scaleEquality = DeepCollectionEquality();

sealed class Encoder<T> {
  final Dim dim;
  final String? fieldName;
  final String? scaleId;
  final ScaleSpec? scale;
  final bool independent;

  const Encoder({required this.dim, this.fieldName, this.scaleId, this.scale, this.independent = false});

  factory Encoder.of({
    required Dim dim,
    required Fun3<T, int, Object?> accessor,
    String? scaleId,
    ScaleSpec? scale,
    String? fieldName,
    bool independent = false,
  }) {
    return FieldEncoder<T>(
      dim: dim,
      fieldName: fieldName,
      scaleId: scaleId,
      scale: scale,
      accessor: accessor,
      independent: independent && dim.isPosDim,
    );
  }

  factory Encoder.valueOf({
    required Object value,
    required Dim dim,
    String? scaleId,
    ScaleSpec? scale,
    String? fieldName,
    bool independent = false,
  }) {
    return ConstantEncoder<T>(
      value: value,
      dim: dim,
      independent: independent && dim.isPosDim,
      fieldName: fieldName,
      scaleId: scaleId,
      scale: scale,
    );
  }

  bool get isIndependent => dim.isPosDim && independent;

  Object? encode(T input, int index);

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is Encoder &&
            runtimeType == other.runtimeType &&
            dim == other.dim &&
            scaleId == other.scaleId &&
            independent == other.independent;
  }

  @override
  int get hashCode => Object.hash(runtimeType, dim, scaleId, independent);

  Encoder<T> copy();
}

final class FieldEncoder<T> extends Encoder<T> {
  final Fun3<T, int, Object?> accessor;

  /// 同名位置字段共享编辑值。未命名时仅共享同一个访问器的编辑。
  @internal
  Object get editKey => fieldName?.isNotEmpty == true ? fieldName! : accessor;

  const FieldEncoder({
    required this.accessor,
    required super.dim,
    required super.fieldName,
    super.independent,
    super.scaleId,
    super.scale,
  });

  @override
  Object? encode(T input, int index) => accessor(input, index);

  @override
  Encoder<T> copy() {
    return FieldEncoder<T>(
      accessor: accessor,
      dim: dim,
      fieldName: fieldName,
      independent: independent,
      scaleId: scaleId,
      scale: scale,
    );
  }
}

final class ConstantEncoder<T> extends Encoder<T> {
  final Object value;

  const ConstantEncoder({
    required this.value,
    required super.dim,
    required super.fieldName,
    super.independent,
    super.scaleId,
    super.scale,
  });

  @override
  Object? encode(T input, int index) => value;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ConstantEncoder &&
            runtimeType == other.runtimeType &&
            dim == other.dim &&
            scaleId == other.scaleId &&
            independent == other.independent &&
            value == other.value;
  }

  @override
  int get hashCode => Object.hash(runtimeType, dim, scaleId, independent, value);

  @override
  Encoder<T> copy() {
    return ConstantEncoder<T>(
      value: value,
      dim: dim,
      fieldName: fieldName,
      independent: independent,
      scaleId: scaleId,
      scale: scale,
    );
  }
}

final class NoneEncoder<T> extends Encoder<T> {
  const NoneEncoder({required super.dim}) : super(fieldName: "", independent: false);

  @override
  Object? encode(T input, int index) => input;

  @override
  Encoder<T> copy() {
    return NoneEncoder(dim: dim);
  }
}

final class ScaleSpec {
  ///指定缩放轴类型，但非一定为用户指定的数据，需要考虑数据集
  final ScaleType? type;

  ///指定domain和range，如果指定了则使用指定数据
  final List<Object> domains;
  final List<Object> ranges;

  ///用于颜色范围的插值，连续数据执行插值，分类数据按 domain 数量采样
  final ColorInterpolator? colorInterpolator;

  ///转换颜色插值器使用的归一化采样位置，只在指定 colorInterpolator 时生效
  final double Function(double)? paletteOffset;

  ///用于分段Scale，如果没传则平分
  final List<double>? stops;

  ///只对domain为时间有效
  final TimeUnit? timeUnit;

  ///是否在最终构建scale时排序传给Scale的domain值
  final bool sortDomain;

  ///是否逆序domain 只有当[sortDomain]==true 才有效
  final bool reverseDomain;

  //============下列及其后面属性只对构建位置相关Scale时才有作用
  ///坐标轴两端空白间距只有在位置通道下有用
  final double outerPadding;

  ///只有在位置通道且是BandScale才有效
  final double innerPadding;

  ///只有在位置通道且是BandScale才有效，确定标签和Tick的对齐方式
  final BandMode bandAxisMode;

  ///指定label 位置 这个被废弃
  final LabelAlign? labelAlign;

  ///下列只对连续型Scale有效
  final bool start0;
  final int splitCount;
  final double? minInterval;
  final double? maxInterval;
  final double? interval;

  ///只对位置通道下支持 TickScale 的 Scale 有效
  final TickMethod? tickMethod;

  ///指定基数(用于在logScale和PowScale中使用)
  final double? base;

  ///是否进行nice 处理，只对位置通道的Scale有效且必须为ContinueScale
  final bool nice;

  const ScaleSpec({
    this.type,
    this.outerPadding = 0,
    this.innerPadding = 0.1,
    this.bandAxisMode = BandMode.cc,
    this.timeUnit,
    this.start0 = true,
    this.domains = const [],
    this.ranges = const [],
    this.splitCount = 5,
    this.minInterval,
    this.maxInterval,
    this.interval,
    this.tickMethod,
    this.base = 10,
    this.nice = true,
    this.labelAlign,
    this.colorInterpolator,
    this.paletteOffset,
    this.stops,
    this.sortDomain = false,
    this.reverseDomain = false,
  });

  /// 分位数的输入包含重复样本，不能通过去重后的分类域传递。
  @internal
  ScaleSpec withDomains(List<Object> values) => ScaleSpec(
    type: type,
    domains: values,
    ranges: ranges,
    colorInterpolator: colorInterpolator,
    paletteOffset: paletteOffset,
    stops: stops,
    timeUnit: timeUnit,
    sortDomain: sortDomain,
    reverseDomain: reverseDomain,
    outerPadding: outerPadding,
    innerPadding: innerPadding,
    bandAxisMode: bandAxisMode,
    labelAlign: labelAlign,
    start0: start0,
    splitCount: splitCount,
    minInterval: minInterval,
    maxInterval: maxInterval,
    interval: interval,
    tickMethod: tickMethod,
    base: base,
    nice: nice,
  );

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ScaleSpec &&
            runtimeType == other.runtimeType &&
            type == other.type &&
            outerPadding == other.outerPadding &&
            innerPadding == other.innerPadding &&
            bandAxisMode == other.bandAxisMode &&
            timeUnit == other.timeUnit &&
            labelAlign == other.labelAlign &&
            start0 == other.start0 &&
            splitCount == other.splitCount &&
            minInterval == other.minInterval &&
            maxInterval == other.maxInterval &&
            interval == other.interval &&
            tickMethod == other.tickMethod &&
            base == other.base &&
            nice == other.nice &&
            colorInterpolator == other.colorInterpolator &&
            paletteOffset == other.paletteOffset &&
            sortDomain == other.sortDomain &&
            reverseDomain == other.reverseDomain &&
            _scaleEquality.equals(ranges, other.ranges) &&
            _scaleEquality.equals(domains, other.domains) &&
            _scaleEquality.equals(stops, other.stops);
  }

  @override
  int get hashCode {
    return Object.hashAll([
      runtimeType,
      type,
      outerPadding,
      innerPadding,
      bandAxisMode,
      timeUnit,
      labelAlign,
      start0,
      splitCount,
      minInterval,
      maxInterval,
      interval,
      tickMethod,
      base,
      nice,
      colorInterpolator,
      paletteOffset,
      sortDomain,
      reverseDomain,
      _scaleEquality.hash(ranges),
      _scaleEquality.hash(domains),
      _scaleEquality.hash(stops),
    ]);
  }
}
