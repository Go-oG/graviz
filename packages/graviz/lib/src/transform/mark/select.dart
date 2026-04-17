import 'package:graviz/graviz.dart';

typedef MarkSelector =
    List<Datum> Function(List<Datum> group, List<Object?> values);

final class MarkSelectors {
  MarkSelectors._();

  static List<Datum> first(List<Datum> group, List<Object?> values) {
    if (group.isEmpty) return const [];
    return [group.first];
  }

  static List<Datum> last(List<Datum> group, List<Object?> values) {
    if (group.isEmpty) return const [];
    return [group.last];
  }

  static List<Datum> max(List<Datum> group, List<Object?> values) {
    if (group.isEmpty) return const [];

    var bestIndex = -1;
    Object? bestValue;

    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      if (bestIndex < 0) {
        bestIndex = i;
        bestValue = v;
        continue;
      }
      if (CompareUtil.compareObj(v, bestValue) > 0) {
        bestIndex = i;
        bestValue = v;
      }
    }

    return bestIndex >= 0 ? [group[bestIndex]] : const [];
  }

  static List<Datum> min(List<Datum> group, List<Object?> values) {
    if (group.isEmpty) return const [];

    var bestIndex = -1;
    Object? bestValue;

    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      if (bestIndex < 0) {
        bestIndex = i;
        bestValue = v;
        continue;
      }
      if (CompareUtil.compareObj(v, bestValue) < 0) {
        bestIndex = i;
        bestValue = v;
      }
    }

    return bestIndex >= 0 ? [group[bestIndex]] : const [];
  }
}

/// Mark 选择转换
/// 按组从 mark 列表中挑选一个或多个代表 mark，常用于最大值、最小值或首尾点标注
class SelectTransform extends MarkTransform {
  /// 分组维度：
  /// - null: 所有 mark 视为一组
  /// - 多个 dim 则按联合 key 分组
  final List<Dim>? groupBy;

  /// 选择依据的通道维度
  final Dim channelDim;

  /// 从单个分组中挑选 mark 的选择函数
  final MarkSelector selector;

  const SelectTransform({
    this.groupBy,
    required this.channelDim,
    required this.selector,
  });

  @override
  Set<Dim> get dataDimSets => Set.unmodifiable([channelDim, ...?groupBy]);

  @override
  List<Object?> get props => [groupBy, channelDim, selector];

  @override
  List<Datum> onPostScaled(
    Context context,
    Mark mark,
    List<Datum> input,
    TransformScope scope,
  ) {
    if (input.isEmpty) return input;

    final groups = _createGroups(input);
    if (groups.isEmpty) return const [];

    final result = <Datum>[];
    for (final group in groups) {
      if (group.isEmpty) continue;

      final values = group
          .map((e) => e.rowData.get(channelDim))
          .toList(growable: false);

      final selected = selector(group, values);
      if (selected.isNotEmpty) {
        result.addAll(selected);
      }
    }
    return result;
  }

  List<List<Datum>> _createGroups(List<Datum> input) {
    final dims = groupBy;
    if (dims == null || dims.isEmpty) {
      return [input];
    }

    final grouped = <String, List<Datum>>{};
    for (final datum in input) {
      final values = dims
          .map((dim) => datum.rowData.get(dim))
          .toList(growable: false);
      final key = GroupUtil.groupKey(values);
      grouped.putIfAbsent(key, () => <Datum>[]).add(datum);
    }

    return grouped.values.toList(growable: false);
  }
}

/// 按 X 通道选择 mark 的转换 是 [SelectTransform] 针对 x 维度的便捷封装
class SelectXTransform extends SelectTransform {
  const SelectXTransform({required super.selector, super.groupBy})
    : super(channelDim: Dim.x);
}

/// 按 Y 通道选择 mark 的转换 是 [SelectTransform] 针对 y 维度的便捷封装
class SelectYTransform extends SelectTransform {
  const SelectYTransform({required super.selector, super.groupBy})
    : super(channelDim: Dim.y);
}
