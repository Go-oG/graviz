import 'package:graviz/graviz.dart';

/// 弹性带宽转换
/// 根据每个 X 域的度量值调整 band scale 的权重，使不同 X 区间具有不同宽度
final class FlexTransform extends MarkTransform {
  /// 用作权重计算的数据字段名
  final Dim by;

  /// 权重计算结果应用的通道
  final Dim channel;

  /// 聚合每个 X 域内度量值的方式，支持内置名称或自定义 [FlexReducer]
  final Reducer<Object?, num> reducer;

  const FlexTransform({this.channel = Dim.x, this.by = Dim.y, this.reducer = Reducers.max});

  @override
  List<Object?> get props => [by, channel, reducer];

  @override
  Set<Dim> get dataDimSets => Set.unmodifiable([by, channel]);

  @override
  Map<Encoder, Scale> onAdjustScales(Context context, Mark mark, List<Datum> input, Map<Encoder, Scale> scales) {
    if (input.isEmpty) return scales;
    final targetEncoder = context.encodeManager.get(mark, channel);
    if (targetEncoder == null) return scales;
    final targetScale = scales[targetEncoder];
    if (targetScale == null) return scales;
    if (targetScale is! BandScale) return scales;
    if (targetScale.domain.isEmpty) return scales;

    final weightMap = _buildWeightMap(input);
    if (weightMap.isEmpty) return scales;

    final flex = targetScale.domain.map((domain) => _weightOf(weightMap, domain)).toList(growable: false);
    final nextScale = ScaleAdapter.copyBandWith(targetScale, flex: flex);
    return {...scales, targetEncoder: nextScale};
  }

  num _weightOf(Map<Object, num> weightMap, Object? value) {
    final weight = weightMap[value];
    if (weight == null) return 1;
    if (weight.isNaN || weight.isInfinite || weight <= 0) return 1;
    return weight;
  }

  Map<Object, num> _buildWeightMap(List<Datum> datumList) {
    final result = TransformUtil.groupDatum(datumList, [channel]);
    final weightMap = <Object, num>{};

    for (final entry in result.entries) {
      final key = _firstChannelValue(entry.value);
      if (key == null) {
        continue;
      }
      final values = entry.value.map((e) => e.rowDimData(by)).toList(growable: false);
      final weight = reducer(key, values);
      if (!weight.isFinite || weight <= 0) {
        continue;
      }
      weightMap[key] = weight;
    }
    return weightMap;
  }

  Object? _firstChannelValue(List<Datum> datumList) {
    for (final datum in datumList) {
      final value = datum.rowDimData(channel);
      if (value != null) {
        return value;
      }
    }
    return null;
  }
}
