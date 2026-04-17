import 'package:graviz/graviz.dart';

/// Y 方向堆叠转换
/// 按分组把 y 区间累加为 y0/y1，分别处理正值和负值堆叠
final class StackMarkTransform extends MarkTransform {
  final Dim channel;

  /// 用于划分堆叠组的维度列表
  final List<Dim> groupBy;

  /// 组内排序方式:
  /// - [FieldDataRowSorter]: 按指定维度依次比较
  /// - [FunctionSorter]: 自定义比较函数
  /// - [OrderTypeSorter]: 内置排序策略 (series / value / sum / maxIndex)
  /// - `null`: 不排序
  final Sorter<DataRow>? sorter;

  /// 是否反转组内堆叠顺序
  final bool reversed;

  const StackMarkTransform({this.groupBy = const [Dim.x], this.channel = Dim.y, this.sorter, this.reversed = false});

  @override
  Set<Dim> get dataDimSets {
    final dims = <Dim>{...groupBy, channel};
    final order = sorter;
    if (order is FieldDataRowSorter) {
      dims.addAll(order.dims);
    } else if (order is OrderTypeSorter) {
      dims.add(Dim.series);
    }
    return Set.unmodifiable(dims);
  }

  @override
  List<Object?> get props => [groupBy, channel, sorter, reversed];

  @override
  List<DataRow> onPreBuild(context, mark, List<DataRow> input) {
    if (input.isEmpty) return input;

    final buckets = GroupUtil.groupDataRows(input, groupBy).first;
    for (final bucket in buckets.values) {
      sorter?.sort(bucket);
      if (reversed && bucket.length > 1) {
        bucket.reverseSelf();
      }
      _stackBucket(bucket);
    }
    return input;
  }

  void _stackBucket(List<DataRow> bucket) {
    final positiveItems = <_StackItem>[];
    final negativeItems = <_StackItem>[];

    for (final dr in bucket) {
      final rawRange = _readRawRange(dr);
      if (rawRange == null) {
        _apply(dr, 0, 0);
        continue;
      }

      final item = _StackItem(dr, rawRange);
      if (item.delta < 0) {
        negativeItems.add(item);
      } else {
        positiveItems.add(item);
      }
    }

    // 负值按照与输入相反的顺序从零基线向外堆叠
    _stackItems(negativeItems.reversed);

    // 正值和零值按照输入顺序从零基线向外堆叠
    _stackItems(positiveItems);
  }

  void _stackItems(Iterable<_StackItem> items) {
    double base = 0;
    for (final item in items) {
      final stackedStart = base + item.range.start;
      final stackedEnd = base + item.range.end;
      _apply(item.row, stackedStart, stackedEnd);
      base += item.delta;
    }
  }

  void _apply(DataRow dr, double stackedStart, double stackedEnd) {
    if (channel.isXPos) {
      dr.set(Dim.x, stackedEnd);
      dr.set(Dim.x0, stackedStart);
      dr.set(Dim.x1, stackedEnd);
    } else if (channel.isYPos) {
      dr.set(Dim.y, stackedEnd);
      dr.set(Dim.y0, stackedStart);
      dr.set(Dim.y1, stackedEnd);
    } else {
      dr.set(channel, [stackedStart, stackedEnd]);
    }
  }

  DoubleRange? _readRawRange(DataRow dr) {
    dynamic value = dr[channel];
    if (value == null) {
      return null;
    }
    if (value is num) {
      return DoubleRange(0, value.toDouble());
    }
    if (value is Iterable) {
      final range = _rangeFromList((value is List) ? value : value.toList());
      if (range != null) {
        return range;
      }
    }
    return null;
  }

  DoubleRange? _rangeFromList(List<dynamic> values) {
    if (values.isEmpty) return null;
    final first = asNum(values.first)?.toDouble();
    final last = asNum(values.last)?.toDouble();

    if (first != null && last != null) {
      return DoubleRange(first, last);
    }
    if (first == null && last == null) {
      return null;
    }
    return DoubleRange(0, (last ?? first)!);
  }
}

final class _StackItem {
  final DataRow row;
  final DoubleRange range;

  const _StackItem(this.row, this.range);

  double get delta => range.end - range.start;
}
