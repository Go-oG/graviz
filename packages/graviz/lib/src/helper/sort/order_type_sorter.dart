import 'package:graviz/graviz.dart';

enum OrderType {
  /// 按 series 维度值排序
  series,

  /// 按值排序
  value,

  /// 按总和排序（跨组聚合）
  sum,

  /// 按最大值所在索引排序（跨组聚合）
  maxIndex,
}

final class OrderTypeSorter implements Sorter<DataRow> {
  final OrderType type;
  final Dim channel;

  const OrderTypeSorter(this.type, {this.channel = Dim.y});

  @override
  void sort(List<DataRow> list) {
    final v = resolveType(type, channel: channel, allRows: list);
    if (v != null) {
      list.sort(v);
    }
  }

  DataRowComparator? resolveType(OrderType type, {required Dim channel, List<DataRow>? allRows}) {
    switch (type) {
      case OrderType.value:
        return (a, b) => CompareUtil.compareObj(
          TransformUtil.rowChannelValue(a, channel),
          TransformUtil.rowChannelValue(b, channel),
        );
      case OrderType.series:
        return (a, b) => CompareUtil.compareObj(TransformUtil.rowSeriesKey(a), TransformUtil.rowSeriesKey(b));
      case OrderType.sum:
        final sums = allRows != null ? _computeSeriesSums(allRows, channel) : <Object?, double>{};
        return (a, b) =>
            CompareUtil.compareObj(sums[TransformUtil.rowSeriesKey(a)], sums[TransformUtil.rowSeriesKey(b)]);
      case OrderType.maxIndex:
        final indexes = allRows != null ? _computeSeriesMaxIndexes(allRows, channel) : <Object?, int>{};
        return (a, b) =>
            CompareUtil.compareObj(indexes[TransformUtil.rowSeriesKey(a)], indexes[TransformUtil.rowSeriesKey(b)]);
    }
  }
}

final class OrderTypeMarkSorter implements Sorter<Datum> {
  final OrderType type;

  final Dim channel;

  const OrderTypeMarkSorter(this.type, {this.channel = Dim.y});

  @override
  void sort(List<Datum> list) {
    final v = resolveType(type, channel: channel, allMarks: list);
    if (v != null) {
      list.sort(v);
    }
  }

  MarkComparator? resolveType(OrderType type, {required Dim channel, List<Datum>? allMarks}) {
    switch (type) {
      case OrderType.value:
        return (a, b) => CompareUtil.compareObj(a.rowDimData(channel), b.rowDimData(channel));
      case OrderType.series:
        return (a, b) => TransformUtil.compareDatumSeries(a, b);
      case OrderType.sum:
      case OrderType.maxIndex:
        final context = allMarks != null ? _MarkAggregateContext(allMarks, channel) : null;
        if (type == OrderType.sum) {
          return (a, b) => CompareUtil.compareObj(
            context?.seriesSum(TransformUtil.datumSeriesKey(a)),
            context?.seriesSum(TransformUtil.datumSeriesKey(b)),
          );
        }
        return (a, b) => CompareUtil.compareObj(
          context?.seriesMaxIndex(TransformUtil.datumSeriesKey(a)),
          context?.seriesMaxIndex(TransformUtil.datumSeriesKey(b)),
        );
    }
  }
}

final class _MarkAggregateContext {
  final Map<SeriesKey, double> _seriesSums = {};
  final Map<SeriesKey, int> _seriesMaxIndexes = {};

  _MarkAggregateContext(List<Datum> datumList, Dim channel) {
    final maxValues = <SeriesKey, double>{};
    for (var i = 0; i < datumList.length; i++) {
      final datum = datumList[i];
      final series = datum.series ?? datum.pickSeriesValue();
      final y = asNum(datum.rowDimData(channel));
      _seriesSums[series] = (_seriesSums[series] ?? 0) + (y ?? 0);
      if (y == null) continue;
      final old = maxValues[series];
      if (old == null || y > old) {
        maxValues[series] = y.toDouble();
        _seriesMaxIndexes[series] = i;
      }
    }
  }

  double seriesSum(SeriesKey series) => _seriesSums[series] ?? 0;

  int seriesMaxIndex(SeriesKey series) => _seriesMaxIndexes[series] ?? 0;
}

Map<Object?, double> _computeSeriesSums(List<DataRow> rows, Dim channel) {
  final sums = <Object?, double>{};
  for (final row in rows) {
    final key = TransformUtil.rowSeriesKey(row);
    final value = TransformUtil.rowChannelValue(row, channel);
    sums[key] = (sums[key] ?? 0) + (value ?? 0);
  }
  return sums;
}

Map<Object?, int> _computeSeriesMaxIndexes(List<DataRow> rows, Dim channel) {
  final maxValues = <Object?, double>{};
  final maxIndexes = <Object?, int>{};
  for (var i = 0; i < rows.length; i++) {
    final row = rows[i];
    final key = TransformUtil.rowSeriesKey(row);
    final value = TransformUtil.rowChannelValue(row, channel);
    if (value == null) continue;
    final v = value.toDouble();
    final old = maxValues[key];
    if (old == null || v > old) {
      maxValues[key] = v;
      maxIndexes[key] = i;
    }
  }
  return maxIndexes;
}
