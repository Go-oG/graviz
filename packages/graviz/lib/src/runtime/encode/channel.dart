import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

///支持局部区间属性填充的 Channel 能力接口
///如果某个 channel 依赖“前一个点”或者“整组统计值”则不适合实现这个接口
///该接口表示支持 对局部区间的 Datum 重新填充属性而不是每次都对整批 DatumList全量重算
///只会在以下条件都满足时才会调用该方法
///1 scale 没变
///2 数据结构没变(长度、顺序、Datum对应关系)
///3 channel 的计算只依赖局部 Datum
abstract interface class RangeFillChannel {
  ///只重新填充指定索引区间内的 Datum 属性
  void fillDatumAttrRanges(Context context, Mark mark, List<Datum> datumList, List<IntRange> ranges);
}

///编码通道基类，负责维护某个维度的值域、Scale 构建入口以及 Datum 属性填充契约
abstract class Channel implements Disposable {
  final Encoder encoder;
  final ValueTracker _tracker = ValueTracker();

  Channel(this.encoder);

  Dim get dim => encoder.dim;

  ValueTracker get tracker => _tracker;

  void visitsDomainValue(void Function(Object value) action) => _tracker.forEachValue(action);

  bool get hasDomainValues => !_tracker.isEmpty;

  DataType? domainDataType() => _tracker.dataType;

  ScaleSpec? get scaleSpec => encoder.scale;

  ///返回有效的 Scale 配置，没有显式配置时使用默认配置
  ScaleSpec get effectiveScaleSpec => scaleSpec ?? const ScaleSpec();

  ///标识当前通道是否需要独立的 Scale key，避免被默认共享 Scale 合并
  bool shouldUseIndependentScaleKey(Mark mark) => false;

  ///是否存在显式 Scale 语义
  bool get hasExplicitScale => scaleSpec != null || encoder.scaleId != null;

  Scale? scaleOf(Context context, Mark mark) => context.scaleManager.get(mark, encoder);

  ///返回当前通道读取数据时可回退使用的额外维度
  List<Dim>? fallbackDims() => null;

  ///根据 diff 增量更新当前通道的值域
  void trackingDomainData(DiffResult<Datum> diffResult) {
    trackDiffValues(diffResult, (datum) => datum.rowDimData(dim));
  }

  ///按指定取值方式增量更新值域
  @protected
  void trackDiffValues(DiffResult<Datum> diffResult, Object? Function(Datum datum) pickValue) {
    for (final v in diffResult.removeSet) {
      _tracker.remove(pickValue(v));
    }

    for (final v in diffResult.oldUpdateSet) {
      _tracker.remove(pickValue(v));
    }

    for (final v in diffResult.newUpdateSet) {
      _tracker.add(pickValue(v));
    }

    for (final v in diffResult.addSet) {
      _tracker.add(pickValue(v));
    }
  }

  void clearTracker() => _tracker.clear();

  ///创建当前通道使用的 Scale
  ///优先使用传入的 Scale 配置
  Scale? createScale(Context context, Mark mark, UniqueList<Object> domainValues, DataType? dataType, ScaleSpec? spec) {
    return onBuildScale(context, mark, spec, domainValues, dataType);
  }

  @protected
  Scale onBuildScale(Context context, Mark mark, ScaleSpec? spec, UniqueList<Object> domainValues, DataType? dataType);

  ///从 Datum 中读取当前通道的原始输入值，必要时回退到额外维度
  Object? pickChannelData(Mark mark, Datum datum, {Dim? dim}) {
    dim ??= encoder.dim;
    final value = datum.rowDimData(dim);
    if (value != null) {
      return value;
    }

    final extraDims = fallbackDims();
    if (extraDims == null || extraDims.isEmpty) {
      return null;
    }

    for (final extraDim in extraDims) {
      if (extraDim == dim) {
        continue;
      }
      final extraValue = datum.rowDimData(extraDim);
      if (extraValue != null) {
        return extraValue;
      }
    }
    return null;
  }

  ///将当前通道计算出的属性写回到 Datum 列表
  void fillDatumAttr(Context context, Mark mark, List<Datum> datumList);

  @override
  void dispose() {
    _tracker.dispose();
  }
}

///基础属性填充通道，将每个 Datum 的通道输出写回到对应 Dim 上
abstract class BasicChannel<Out> extends Channel {
  BasicChannel(super.encoder);

  @override
  void fillDatumAttr(Context context, Mark mark, List<Datum> datumList) {
    final targetDim = encoder.dim;
    for (var i = 0; i < datumList.length; i++) {
      final datum = datumList[i];
      datum.set(targetDim, onCreateAttr(context, mark, datum, i));
    }
  }

  ///按索引区间重新填充 Datum 属性
  @protected
  void fillDatumAttrRangesByIndex(Context context, Mark mark, List<Datum> datumList, List<IntRange> ranges) {
    final targetDim = encoder.dim;
    for (final range in ranges) {
      final start = range.start.clamp(0, datumList.length);
      final end = range.end.clamp(0, datumList.length);
      for (var i = start; i < end; i++) {
        final datum = datumList[i];
        datum.set(targetDim, onCreateAttr(context, mark, datum, i));
      }
    }
  }

  ///创建单个 Datum 在当前通道上的输出属性
  @protected
  Out? onCreateAttr(Context context, Mark mark, Datum datum, int listIndex);

  ///将原始值或 Scale 输出值解析为当前通道的目标类型
  @protected
  Out? parseToAttr(Mark mark, Object? v) {
    if (v == null) return null;
    if (v is Out) {
      return v as Out;
    }
    return null;
  }
}

///离散映射通道基类，只适合构建 Range 是离散型数据的通道
abstract class DiscreteChannel<Out> extends BasicChannel<Out> {
  DiscreteChannel(super.encoder);

  @override
  Scale onBuildScale(Context context, Mark mark, ScaleSpec? spec, UniqueList<Object> domainValues, DataType? dataType) {
    final resolvedDataType = _resolveDataType(domainValues, dataType);
    final domains = _resolveDomains(spec, domainValues, resolvedDataType);
    final ranges = _resolveRanges(context, mark, spec, domains);

    return OrdinalScale(domain: domains, range: ranges);
  }

  ///解析离散通道 domain，显式 domains 优先于收集到的值域
  Iterable<Object> _resolveDomains(ScaleSpec? spec, UniqueList<Object> domainValues, DataType dataType) {
    if (spec != null && spec.domains.isNotEmpty) {
      return spec.domains;
    }
    return domainValues;
  }

  ///解析离散通道 range，显式 ranges 可解析时优先使用
  List<Object> _resolveRanges(Context context, Mark mark, ScaleSpec? spec, Iterable<Object> domains) {
    final specRanges = _resolveSpecRanges(mark, spec?.ranges);
    if (specRanges != null) {
      return _fitRanges(domains.length, specRanges).cast<Object>();
    }
    final created = createRanges(context, mark, domains, spec);
    return created.cast<Object>();
  }

  List<Out> _fitRanges(int domainCount, List<Out> ranges) {
    if (domainCount <= 0 || ranges.isEmpty) {
      return ranges;
    }
    if (ranges.length == domainCount) {
      return ranges;
    }
    if (ranges.length > domainCount) {
      return ranges.take(domainCount).toList();
    }
    return List<Out>.generate(domainCount, (i) => ranges[i % ranges.length]);
  }

  ///尝试将显式ranges 解析为当前通道输出类型
  List<Out>? _resolveSpecRanges(Mark mark, List<Object>? ranges) {
    if (ranges == null || ranges.isEmpty) {
      return null;
    }
    final result = <Out>[];
    for (final range in ranges) {
      final parsed = parseToAttr(mark, range);
      if (parsed == null) {
        return null;
      }
      result.add(parsed);
    }
    return result;
  }

  ///解析值域数据类型，优先使用外部传入的数据类型
  DataType _resolveDataType(UniqueList<Object> domainValues, DataType? dataType) {
    if (dataType != null) {
      return dataType;
    }
    if (domainValues.isEmpty) {
      return DataType.other;
    }

    final fv = domainValues.first;
    if (fv is String) {
      return DataType.string;
    }
    if (fv is DateTime) {
      return DataType.time;
    }
    if (fv is num) {
      return DataType.number;
    }
    return DataType.other;
  }

  ///创建单个 Datum 的离散映射输出，直接值优先于 Scale 映射
  @override
  Out? onCreateAttr(Context context, Mark mark, Datum datum, int listIndex) {
    final raw = pickChannelData(mark, datum);
    if (!hasExplicitScale) {
      final parseValue = parseToAttr(mark, raw);
      if (parseValue is Out) {
        return parseValue;
      }
    }
    final scale = scaleOf(context, mark);
    if (scale == null) {
      return null;
    }
    final v = scale.map(raw);
    return parseToAttr(mark, v);
  }

  ///根据 domain 创建默认离散 range
  List<Out> createRanges(Context context, Mark mark, Iterable<Object> domains, ScaleSpec? spec);
}

///字符串离散映射通道基类
abstract class StringDiscreteChannel extends DiscreteChannel<String> {
  StringDiscreteChannel(super.encoder);

  @override
  List<String> createRanges(Context context, Mark mark, Iterable<Object> domains, ScaleSpec? spec) {
    return domains.map((e) => e.toString()).toList();
  }
}

///视觉相关 Channel 的基类，负责在直接视觉值和 Scale 映射之间选择合适的输出路径
abstract class VisualChannel<V> extends BasicChannel<V> {
  VisualChannel(super.encoder);

  @override
  V? parseToAttr(Mark mark, Object? v);

  ///构建视觉通道的 Scale，直接视觉值优先保留原始映射
  @override
  Scale onBuildScale(context, mark, spec, domainValues, dataType) {
    final directRanges = _directRangeValues(mark, spec, domainValues);
    if (directRanges != null) {
      return OrdinalScale<Object, V>(domain: domainValues, range: directRanges);
    }

    final ranges = resolveRangeValues(mark, spec?.ranges) ?? defaultRangeValues(context, dataType);
    return ScaleInfer<V>().inferScale(
      context,
      dataType: dataType,
      mark: mark,
      dim: dim,
      domains: domainValues,
      ranges: ranges,
      spec: spec,
      rangesResolved: true,
    );
  }

  ///创建单个 Datum 的视觉属性，非强制 Scale 通道会优先使用直接视觉值
  @override
  V? onCreateAttr(Context context, Mark mark, Datum datum, int listIndex) {
    final raw = normalizeScaleValue(pickChannelData(mark, datum));
    if (raw == null) {
      return null;
    }
    if ((!forceUseScale || encoder is ConstantEncoder) && !hasExplicitScale) {
      final direct = parseToAttr(mark, raw);
      if (direct != null) {
        return direct;
      }
    }
    final scale = scaleOf(context, mark);
    if (scale == null) return null;
    try {
      final sv = scaleInput(raw, scale);
      final v = scale.map(sv);
      return parseToAttr(mark, v);
    } catch (e, s) {
      logW("解析错误:scale: $scale\n raw:$raw\nerror:$e", s);
      return null;
    }
  }

  List<V>? resolveRangeValues(Mark mark, List<Object>? values) {
    if (values == null || values.isEmpty) return null;
    final List<V> result = [];
    for (final item in values) {
      final parsed = parseToAttr(mark, item);
      if (parsed == null) return null;
      result.add(parsed);
    }
    return result.isEmpty ? null : result;
  }

  ///标识当前视觉通道是否必须经过 Scale 映射
  bool get forceUseScale => false;

  ///转换用于追踪值域和映射前的输入值
  @protected
  Object? normalizeScaleValue(Object? value) => value;

  @override
  void trackingDomainData(DiffResult<Datum> diffResult) {
    trackDiffValues(diffResult, (datum) => normalizeScaleValue(datum.rowDimData(dim)));
  }

  ///转换用于 scale.map 的输入值
  @protected
  Object? scaleInput(Object? value, Scale scale) {
    if (value is DateTime) {
      switch (scale.scaleType) {
        case ScaleType.linear:
        case ScaleType.log:
        case ScaleType.power:
        case ScaleType.color:
        case ScaleType.quantile:
        case ScaleType.threshold:
          return value.millisecondsSinceEpoch.toDouble();
        default:
          return value;
      }
    }
    return value;
  }

  ///直接视觉值通道使用独立 Scale key，避免被默认共享映射覆盖
  @override
  bool shouldUseIndependentScaleKey(Mark mark) {
    if (scaleSpec != null || encoder.scaleId != null) {
      return false;
    }
    if (!hasDomainValues) {
      return false;
    }
    return _hasDirectRangeValues(mark, effectiveScaleSpec);
  }

  ///当前通道在没有显式 range 时使用的默认 range
  List<V> defaultRangeValues(Context context, DataType? dataType);

  ///当 domain 全部是可直接解析的视觉值时，生成与 domain 一一对应的 range
  List<V>? _directRangeValues(Mark mark, ScaleSpec? spec, Iterable<Object> domainValues) {
    if (!_allowDirectRangeValues(spec)) {
      return null;
    }
    if (forceUseScale && encoder is! ConstantEncoder) {
      return null;
    }

    final result = <V>[];
    var hasValue = false;
    for (final value in domainValues) {
      hasValue = true;
      final parsed = parseToAttr(mark, value);
      if (parsed == null) {
        return null;
      }
      result.add(parsed);
    }
    return hasValue ? result : null;
  }

  bool _hasDirectRangeValues(Mark mark, ScaleSpec? spec) {
    if (!_allowDirectRangeValues(spec)) {
      return false;
    }
    if (forceUseScale && encoder is! ConstantEncoder) {
      return false;
    }
    var hasValue = false;
    var valid = true;
    visitsDomainValue((value) {
      if (!valid) return;
      hasValue = true;
      valid = parseToAttr(mark, value) != null;
    });
    return hasValue && valid;
  }

  bool _allowDirectRangeValues(ScaleSpec? spec) {
    if (spec == null) {
      return true;
    }
    return spec.type == null && spec.domains.isEmpty && spec.ranges.isEmpty;
  }
}
