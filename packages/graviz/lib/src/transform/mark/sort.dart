import 'package:graviz/graviz.dart';

/// 通用数据排序转换
/// 使用自定义比较函数对任意类型的数据列表排序，并可截取前 N 项
class SortMarkTransform extends MarkTransform {
  final Comparator<DataRow> sortFun;

  const SortMarkTransform(this.sortFun);

  @override
  List<Object?> get props => [sortFun];

  @override
  List<DataRow> onPreBuild(Context context, Mark<dynamic> mark, List<DataRow> input) {
    input.sort(sortFun);
    return input;
  }

  @override
  Set<Dim> get dataDimSets => const {};
}

/// 按通道值排序或裁剪数据的转换
///
/// 执行顺序：
/// - 先按 [group] 把数据拆成多个分组，空列表表示全部数据为一个分组
/// - 每个分组内部使用 [by] 维度的首个值排序，排序相等时保持原输入顺序
/// - 使用 [reducer] 聚合每个分组的 [by] 值得到组权重，按组权重对分组排序
/// - [reverse] 为 true 时反转排序方向
/// - [slice] 不为空时，只保留排序后的前 [slice] 个分组的数据
///
/// scale domain 排序：
/// - 会按 [channel] 收集离散 domain，并使用 [reducer] 聚合同一 domain 下的 [by] 值
/// - 只支持可复制 domain 的 [BandScale] 和 [OrdinalScale]
///
/// [ordinal] 控制是否重排数据顺序：
/// - false: 按组排序后的顺序重排数据，组内按 [by] 排序
/// - true: 不改变数据顺序，只按组排序后保留前 [slice] 个分组的数据，
///   同时调整 [channel] 对应 scale 的 domain 顺序
///
/// 当 [ordinal] 为 true 且设置 [slice] 时，会按组聚合排序结果选择前 [slice] 个分组，
/// 但返回顺序仍保留输入顺序，适用于只想筛选 top N 分组而不改变 mark 创建顺序的场景
///
/// 示例：
/// ```dart
/// SortByMarkTransform(
///   channel: Dim.x,
///   by: Dim.y,
///   group: [Dim.series],
///   slice: 3,
///   reverse: true,
/// )
/// ```
class SortByMarkTransform extends MarkTransform {
  /// 排序依据维度
  final Dim by;

  /// 待排序目标通道
  final Dim channel;

  /// 是否反转排序结果
  final bool reverse;

  /// 分组维度，空列表表示不分组
  final List<Dim> group;

  /// 每个分组保留的排序后前 N 个分组的数据
  /// - null: 不裁剪
  /// - 小于 0: 不裁剪
  /// - 大于等于分组数量: 不裁剪
  /// - 等于 0: 不保留任何数据
  final int? slice;

  /// 是否只改 domain 而不改数据顺序
  /// - true: 类似 G2 里的 ordinal=true，只调整 scale domain
  /// - false: 会在 beforeScale 阶段重排 DataRow 顺序
  final bool ordinal;

  /// 对同一目标 domain 下的多个值进行聚合后再排序的函数
  final Reducer<Object?, num> reducer;

  const SortByMarkTransform({
    this.channel = Dim.x,
    this.by = Dim.y,
    this.reverse = false,
    this.group = const [],
    this.slice,
    this.ordinal = true,
    this.reducer = Reducers.max,
  });

  @override
  Set<Dim> get dataDimSets => Set.unmodifiable({by, channel, ...group});

  @override
  List<Object?> get props => [channel, by, reverse, group, slice, ordinal, reducer];

  @override
  List<DataRow> onPreBuild(context, mark, List<DataRow> input) {
    if (input.isEmpty) return input;

    final groups = _groupRows(input);
    final sortedGroups = _sortGroups(input, groups);
    final keptGroups = _sliceGroups(sortedGroups);

    if (ordinal) {
      if (slice == null) return input;

      final kept = <int>{};
      for (final group in keptGroups) {
        kept.addAll(group.indices);
      }
      if (kept.length == input.length) return input;
      final result = <DataRow>[];
      for (var i = 0; i < input.length; i++) {
        if (kept.contains(i)) {
          result.add(input[i]);
        }
      }
      return result;
    }

    return keptGroups.expand((group) {
      return _sortIndices(input, group.indices).map((i) => input[i]);
    }).toList();
  }

  @override
  Map<Encoder, Scale> onAdjustScales(context, mark, List<Datum> input, Map<Encoder, Scale> scales) {
    if (!ordinal) return scales;
    if (input.isEmpty || scales.isEmpty) return scales;

    final encoder = context.channelOf(mark, channel)?.encoder ?? context.encoderOf(mark, channel);
    if (encoder == null) return scales;
    final oldScale = scales[encoder];
    if (oldScale == null) return scales;

    final domainList = oldScale.domain.toList();
    final domainWeightMap = <Object, num>{};
    final groupMap = groupMarksByChannel(input, channel);
    for (final entry in groupMap.entries) {
      if (entry.value.isEmpty) {
        continue;
      }
      final key = entry.key;
      final values = entry.value.expand((e) => rowDimValues(e.rowData, by)).toList();
      final v = reducer(key, values);
      if (!v.isFinite) {
        continue;
      }
      domainWeightMap[key] = v;
    }
    if (domainWeightMap.isEmpty) {
      return scales;
    }

    final sortedDomain = domainList;
    sortedDomain.sort((a, b) {
      final av = domainWeightMap[a];
      final bv = domainWeightMap[b];
      if (av == null && bv == null) return 0;
      if (av == null) return 1;
      if (bv == null) return -1;
      return av.compareTo(bv);
    });
    if (reverse) {
      sortedDomain.reverseSelf();
    }

    final nextScale = _copyScaleWithDomains(oldScale, sortedDomain.nonNulls);
    if (nextScale == null) return scales;

    final next = <Encoder, Scale>{...scales};
    next[encoder] = nextScale;
    return next;
  }

  List<_RowGroup> _groupRows(List<DataRow> input) {
    if (group.isEmpty) {
      return [_RowGroup('', List<int>.generate(input.length, (i) => i))];
    }

    final grouped = <String, _RowGroup>{};
    for (var i = 0; i < input.length; i++) {
      final key = TransformUtil.groupKeyOfRow(input[i], group);
      grouped.putIfAbsent(key, () => _RowGroup(key, <int>[])).indices.add(i);
    }
    return grouped.values.toList(growable: false);
  }

  List<int> _sortIndices(List<DataRow> input, List<int> indices) {
    if (indices.length <= 1) return indices;

    final sorted = List<int>.from(indices);
    sorted.sort((a, b) {
      final c = CompareUtil.compareObj(_rowSortValue(input[a]), _rowSortValue(input[b]), reverse: reverse);
      return c == 0 ? a.compareTo(b) : c;
    });
    return sorted;
  }

  List<_RowGroup> _sortGroups(List<DataRow> input, List<_RowGroup> groups) {
    if (groups.length <= 1) return groups.toList();

    final sorted = <_WeightedRowGroup>[];
    for (var i = 0; i < groups.length; i++) {
      final group = groups[i];
      sorted.add(_WeightedRowGroup(group, _groupSortWeight(input, group), i));
    }

    sorted.sort((a, b) {
      final c = CompareUtil.compareObj(a.weight, b.weight, reverse: reverse);
      return c == 0 ? a.order.compareTo(b.order) : c;
    });
    return sorted.map((item) => item.group).toList(growable: false);
  }

  num _groupSortWeight(List<DataRow> input, _RowGroup group) {
    final values = <Object?>[];
    for (final i in group.indices) {
      values.add(_rowSortValue(input[i]));
    }
    return reducer(group.key, values);
  }

  List<_RowGroup> _sliceGroups(List<_RowGroup> groups) {
    final size = slice;
    if (size == null || size < 0 || size >= groups.length) {
      return groups;
    }
    return groups.take(size).toList();
  }

  Object? _rowSortValue(DataRow row) => rowDimValues(row, by).firstOrNull;

  Scale? _copyScaleWithDomains(Scale scale, Iterable<Object> domains) {
    if (scale is BandScale) {
      return ScaleAdapter.copyBandWith(scale, domains: domains);
    }
    if (scale is OrdinalScale) {
      return OrdinalScale(domain: domains, range: scale.range, unknown: scale.unknown);
    }
    return null;
  }
}

/// X domain 排序转换 是 [SortByMarkTransform] 针对 x 维度的便捷封装
class SortXMarkTransform extends SortByMarkTransform {
  const SortXMarkTransform({
    super.by = Dim.y,
    super.reverse,
    super.group = const [Dim.x],
    super.slice,
    super.ordinal,
    super.reducer,
  }) : super(channel: Dim.x);
}

/// Y domain 排序转换 是 [SortByMarkTransform] 针对 y 维度的便捷封装
class SortYMarkTransform extends SortByMarkTransform {
  const SortYMarkTransform({
    super.by = Dim.x,
    super.reverse,
    super.group = const [Dim.y],
    super.slice,
    super.ordinal,
    super.reducer,
  }) : super(channel: Dim.y);
}

class SortColorMarkTransform extends SortByMarkTransform {
  const SortColorMarkTransform({
    super.by = Dim.y,
    super.reverse,
    super.group = const [Dim.color],
    super.slice,
    super.ordinal,
    super.reducer,
  }) : super(channel: Dim.color);
}

final class _RowGroup {
  final Object key;
  final List<int> indices;

  const _RowGroup(this.key, this.indices);
}

final class _WeightedRowGroup {
  final _RowGroup group;
  final num weight;
  final int order;

  const _WeightedRowGroup(this.group, this.weight, this.order);
}
