import 'package:graviz/graviz.dart';

/// X 方向分组并列转换
/// 将同一 X band 内不同系列的 [Datum] 沿 X 方向拆分成并列槽位
class DodgeTransform extends MarkTransform {
  /// 用于识别同一并列组的维度列表，默认按 X 分组
  final List<Dim> groupBy;

  /// 组内排序方式:
  /// - [FieldMarkSorter]: 按 [Datum] 对应数据行的字段依次比较
  /// - [FunctionSorter]: 自定义比较函数
  /// - [AccessorSorter]: 按取值函数返回值排序
  /// - [OrderTypeSorter]: 内置排序策略 (series / value / sum / maxIndex)
  /// - `null`: 不排序（按出现顺序）
  final Sorter<Datum>? order;

  /// 是否反转最终并列顺序
  final bool reverse;

  /// 并列槽位之间的间距比例
  final double padding;

  /// 参与跨 Mark 并列的 Mark 类型，空列表表示不过滤
  final List<MarkType> markTypes;

  /// 参与跨 Mark 并列的 X 轴 ID，空列表表示不过滤
  final List<String> axisIds;

  const DodgeTransform({
    this.groupBy = const [Dim.x],
    this.order,
    this.reverse = false,
    this.padding = 0.1,
    this.markTypes = const [],
    this.axisIds = const [],
  });
  const DodgeTransform.ofY({
    this.groupBy = const [Dim.y],
    this.order,
    this.reverse = false,
    this.padding = 0.1,
    this.markTypes = const [MarkType.interval],
    this.axisIds = const [],
  });

  @override
  List<Object?> get props => [groupBy, order, reverse, padding, markTypes, axisIds];

  @override
  Set<Dim> get dataDimSets {
    final dims = <Dim>{...groupBy};
    final order = this.order;
    if (order is FieldMarkSorter) {
      dims.addAll(order.dims);
    }
    return Set.unmodifiable(dims);
  }

  @override
  List<Datum> onPostScaled(Context context, Mark mark, List<Datum> input, TransformScope scope) {
    if (!_matchesMark(mark) || !_matchesAxis(_axisIdOf(scope, mark))) {
      return input;
    }
    apply(input);
    return input;
  }

  @override
  Iterable<Mark> onPostScaledComplete(TransformScope scope, Mark mark) {
    final group = _sharedDodgeGroup(scope, mark);
    if (group == null || group.marks.length <= 1) {
      return const [];
    }
    final triggerMark = _firstRequestedMark(group.marks, scope.requestedMarks);
    if (triggerMark == null || !identical(triggerMark, mark)) {
      return const [];
    }

    final datumList = <Datum>[];
    for (final mark in group.marks) {
      final frame = scope.frameOf(mark);
      if (frame != null) {
        datumList.addAll(frame.datumList);
      }
    }
    group.transform.apply(datumList);
    return group.marks;
  }

  Mark? _firstRequestedMark(List<Mark> marks, Set<Mark> requestedMarks) {
    for (final mark in marks) {
      if (requestedMarks.contains(mark)) {
        return mark;
      }
    }
    return null;
  }

  void apply(List<Datum> input) {
    if (input.isEmpty) return;
    final seriesDomain = _fillSeries(input);
    final comparator = order;
    final groupMap = TransformUtil.groupDatum(input, groupBy);
    for (final datumList in groupMap.values) {
      if (comparator != null && datumList.length > 1) {
        _sortDatumList(datumList, input);
      }
      if (reverse && datumList.length > 1) {
        datumList.reverseSelf();
      }
      _dodgeGroup(datumList, seriesDomain);
    }
  }

  void _sortDatumList(List<Datum> list, List<Datum> allMarks) {
    final sorter = order;
    if (sorter == null) return;
    if (sorter is OrderTypeMarkSorter) {
      final comparator = sorter.resolveType(sorter.type, channel: sorter.channel, allMarks: allMarks);
      if (comparator != null) {
        list.sort(comparator);
      }
      return;
    }
    sorter.sort(list);
  }

  List<SeriesKey> _fillSeries(List<Datum> list) {
    final values = <Object>[];

    for (final datum in list) {
      final value = _seriesValueOf(datum);
      if (!values.contains(value)) {
        values.add(value);
      }
    }

    final domain = <SeriesKey>[];
    for (var i = 0; i < values.length; i++) {
      final value = values[i];
      if (value is SeriesKey) {
        domain.add(SeriesKey(dim: value.dim, index: i, value: value.value));
      } else {
        domain.add(SeriesKey(dim: Dim.series, index: i, value: value));
      }
    }

    for (final datum in list) {
      final value = _seriesValueOf(datum);
      final index = values.indexOf(value);
      datum.series = domain[index];
    }

    return domain;
  }

  Object _seriesValueOf(Datum datum) {
    final attrSeries = datum.get(Dim.series);
    if (attrSeries is SeriesKey) return attrSeries;
    if (attrSeries != null) return attrSeries;

    final rowSeries = datum.rowData.get(Dim.series);
    if (rowSeries is SeriesKey) return rowSeries;
    if (rowSeries != null) return rowSeries;

    final style = datum.rowData.get(Dim.style);
    if (style != null) return style;
    return '';
  }

  void _dodgeGroup(List<Datum> list, List<SeriesKey> seriesDomain) {
    if (list.isEmpty) return;

    final pos = _findPosition(list);
    if (pos == null || pos.band == null) return;
    _adjust(pos, list, seriesDomain);
  }

  void _adjust(DatumPosition pos, List<Datum> list, List<SeriesKey> seriesDomain) {
    if (list.isEmpty || pos.band == null) return;
    final domain = _visibleSeriesDomain(list, seriesDomain);
    if (domain.isEmpty) return;
    final band = pos.band!;
    final start = band.start.value;
    final end = band.end.value;
    final range = end - start;

    if (range <= 0) return;

    final count = domain.length;
    final safePadding = padding < 0 ? 0 : padding;

    final denominator = count + (count - 1) * safePadding;
    final itemWidth = denominator <= 0 ? 0 : range / denominator;
    final gap = itemWidth * safePadding;
    final slotBySeries = <SeriesKey, _DodgeSlot>{};

    double left = start;
    for (final series in domain) {
      final right = left + itemWidth;
      final center = (left + right) / 2;
      slotBySeries[series] = _DodgeSlot(left, center, right);
      left = right + gap;
    }

    for (final item in list) {
      final slot = slotBySeries[_seriesKeyOf(item)];
      if (slot == null) continue;
      item.xList = [TransformUtil.copyPosition(pos, slot.left), TransformUtil.copyPosition(pos, slot.right)];
    }
  }

  List<SeriesKey> _visibleSeriesDomain(List<Datum> group, List<SeriesKey> seriesDomain) {
    if (order == null) {
      final present = <SeriesKey>{for (final datum in group) _seriesKeyOf(datum)};
      return seriesDomain.where(present.contains).toList(growable: false);
    }

    final domain = <SeriesKey>[];
    for (final datum in group) {
      final series = _seriesKeyOf(datum);
      if (!domain.contains(series)) {
        domain.add(series);
      }
    }
    return domain;
  }

  SeriesKey _seriesKeyOf(Datum datum) {
    return datum.series ?? datum.pickSeriesValue();
  }

  DatumPosition? _findPosition(List<Datum> list) {
    for (final d in list) {
      final vp = TransformUtil.findBandX(d);
      if (vp != null) return vp;
    }
    return null;
  }

  _SharedDodgeGroup? _sharedDodgeGroup(TransformScope scope, Mark mark) {
    final candidate = _sharedDodgeCandidateOf(scope, mark);
    if (candidate == null) {
      return null;
    }

    _SharedDodgeGroup? group;
    for (final item in scope.context.marks) {
      final itemCandidate = _sharedDodgeCandidateOf(scope, item);
      if (itemCandidate != null && itemCandidate.key == candidate.key) {
        group ??= _SharedDodgeGroup(itemCandidate.transform);
        group.marks.add(itemCandidate.mark);
      }
    }
    return group;
  }

  _SharedDodgeCandidate? _sharedDodgeCandidateOf(TransformScope scope, Mark mark) {
    final transform = _explicitDodgeXOf(mark);
    if (transform == null) {
      return null;
    }
    if (!transform._matchesMark(mark)) {
      return null;
    }
    final frame = scope.frameOf(mark);
    if (frame == null || frame.datumList.isEmpty) {
      return null;
    }
    final axisId = _axisIdOf(scope, mark);
    if (!transform._matchesAxis(axisId)) {
      return null;
    }
    final scaleKey = scope.scaleKeyOf(mark, Dim.x);
    if (scaleKey == null) {
      return null;
    }
    return _SharedDodgeCandidate(
      mark: mark,
      transform: transform,
      key: _sharedDodgeKey(scope, mark, scaleKey, transform),
    );
  }

  DodgeTransform? _explicitDodgeXOf(Mark mark) {
    DodgeTransform? result;
    for (final transform in mark.inputTransforms) {
      if (transform is DodgeTransform) {
        result = transform;
      }
    }
    return result;
  }

  String _sharedDodgeKey(TransformScope scope, Mark mark, String scaleKey, DodgeTransform transform) {
    final groupBy = transform.groupBy.map((dim) => dim.name).join(',');
    final markTypes = transform.markTypes.map((type) => type.name).join(',');
    final axisIds = transform.axisIds.join(',');
    final orderKey = transform.order == null ? '' : transform.order.hashCode.toString();
    return [
      scope.context.coordKeyOfMark(mark),
      scaleKey,
      groupBy,
      markTypes,
      axisIds,
      transform.padding,
      transform.reverse,
      orderKey,
    ].join('|');
  }

  bool _matchesMark(Mark mark) {
    return markTypes.isEmpty || markTypes.contains(mark.markType);
  }

  bool _matchesAxis(String? axisId) {
    return axisIds.isEmpty || (axisId != null && axisIds.contains(axisId));
  }

  String? _axisIdOf(TransformScope scope, Mark mark) {
    return scope.context.encodeManager.get(mark, Dim.x)?.scaleId;
  }
}

final class _DodgeSlot {
  final double left;
  final double center;
  final double right;

  const _DodgeSlot(this.left, this.center, this.right);
}

final class _SharedDodgeGroup {
  final DodgeTransform transform;
  final List<Mark> marks = [];

  _SharedDodgeGroup(this.transform);
}

final class _SharedDodgeCandidate {
  final Mark mark;
  final DodgeTransform transform;
  final String key;

  const _SharedDodgeCandidate({required this.mark, required this.transform, required this.key});
}
