import 'package:graviz/graviz.dart';

/// reducer(I, V)
/// I: 当前组内 mark 下标列表
/// V: 对应 orderBy 提取出来的值列表
typedef StackEnterReducer = num Function(List<int> indexes, List<num> values);

/// 堆叠入场动画转换
/// 按分组顺序为 mark 设置 enterDuration 和 enterDelay，使组间动画依次进入
final class StackEnterTransform extends MarkTransform {
  /// 用于划分动画批次的分组维度
  final List<Dim> groupBy;

  /// 组间排序方式
  /// - `null`: 不排序
  final Sorter? order;

  /// 对排序维度值进行聚合并生成批次排序值的函数
  final StackEnterReducer reducer;

  /// 是否反转动画批次顺序
  final bool reverse;

  /// 如果指定，则表示总时长，会平均分给每组
  /// 否则优先读取 mark 上已有 enterDuration，没有则回退到默认值
  final Duration? duration;

  /// 未指定总时长时使用的默认总动画时长
  final Duration defaultTotalDuration;

  const StackEnterTransform({
    this.groupBy = const [Dim.x],
    this.order,
    this.reducer = _defaultReducer,
    this.reverse = false,
    this.duration,
    this.defaultTotalDuration = const Duration(milliseconds: 3000),
  });

  @override
  Set<Dim> get dataDimSets {
    final order = this.order;
    if (order is FieldMarkSorter) {
      return Set.unmodifiable([...groupBy, ...order.dims]);
    }
    return Set.unmodifiable(groupBy);
  }

  @override
  List<Object?> get props => [
    groupBy,
    order,
    reducer,
    reverse,
    duration,
    defaultTotalDuration,
  ];

  static num _defaultReducer(List<int> indexes, List<num> values) {
    if (indexes.isEmpty) return 0;
    return values[indexes.first];
  }

  @override
  List<Datum> onPostScaled(
    Context context,
    Mark mark,
    List<Datum> input,
    TransformScope scope,
  ) {
    if (input.isEmpty) return input;

    var groups = _createNestedGroups(context, mark, input);
    if (groups.isEmpty) return input;

    final order = this.order;
    if (order != null) {
      final orderValues = _resolveOrderValues(context, mark, input, order);
      groups.sort((a, b) {
        final av = reducer(a, orderValues);
        final bv = reducer(b, orderValues);
        return av.compareTo(bv);
      });
      if (reverse) {
        groups.reverseSelf();
      }
    }

    final groupDuration =
        (duration ?? defaultTotalDuration).inMicroseconds /
        Duration.microsecondsPerMillisecond /
        groups.length;
    final enterDurations = List<num>.filled(input.length, groupDuration);

    if (duration == null) {
      for (var i = 0; i < input.length; i++) {
        enterDurations[i] = _markNum(
          input[i],
          Dim.enterDuration,
          fallback: groupDuration,
        );
      }
    }

    final oldDelays = List<num>.generate(
      input.length,
      (i) => _markNum(input[i], Dim.enterDelay, fallback: 0),
    );
    final newDelays = List<num>.filled(input.length, 0);

    num passedDelay = 0;
    for (final group in groups) {
      num maxDuration = 0;
      for (final markIndex in group) {
        final d = enterDurations[markIndex];
        if (d > maxDuration) {
          maxDuration = d;
        }
      }
      for (final markIndex in group) {
        newDelays[markIndex] = oldDelays[markIndex] + passedDelay;
      }
      passedDelay += maxDuration;
    }

    for (var i = 0; i < input.length; i++) {
      final datum = input[i];
      datum.set(
        Dim.enterDuration,
        Duration(microseconds: (enterDurations[i] * Duration.microsecondsPerMillisecond).round()),
      );
      datum.set(
        Dim.enterDelay,
        Duration(microseconds: (newDelays[i] * Duration.microsecondsPerMillisecond).round()),
      );
    }
    return input;
  }

  List<num> _resolveOrderValues(
    Context context,
    Mark mark,
    List<Datum> datumList,
    Sorter order,
  ) {
    if (order is FieldMarkSorter && order.dims.isNotEmpty) {
      return List<num>.generate(
        datumList.length,
        (i) => _toNum(_valueOfMark(context, mark, datumList[i], order.dims.first)),
      );
    }
    return List<num>.filled(datumList.length, 0);
  }

  List<List<int>> _createNestedGroups(
    Context context,
    Mark mark,
    List<Datum> datumList,
  ) {
    if (groupBy.isEmpty) {
      return [List<int>.generate(datumList.length, (i) => i)];
    }

    List<List<int>> groups = [List<int>.generate(datumList.length, (i) => i)];
    for (final by in groupBy) {
      final nextGroups = <List<int>>[];
      for (final group in groups) {
        final map = <String, List<int>>{};
        for (final index in group) {
          final value = _valueOfMark(context, mark, datumList[index], by);
          final key = _groupKey(value);
          map.putIfAbsent(key, () => <int>[]).add(index);
        }
        nextGroups.addAll(map.values);
      }
      groups = nextGroups;
    }
    return groups;
  }

  String _groupKey(Object? value) {
    if (value is List) {
      return value.map((e) => e?.toString() ?? 'null').join('|');
    }
    return value?.toString() ?? 'null';
  }

  Object? _valueOfMark(Context context, Mark mark, Datum datum, Object by) {
    final row = datum.rowData;
    if (by is Dim) return row.get(by);
    if (by is List) {
      return by.map((e) => _valueOfMark(context, mark, datum, e)).toList(growable: false);
    }

    throw ArgumentError('Unsupported group/order key: $by');
  }

  num _markNum(Datum datum, Dim key, {required num fallback}) {
    return _toNum(datum.get(key), fallback: fallback);
  }

  num _toNum(Object? value, {num fallback = 0}) {
    if (value == null) return fallback;
    if (value is num) return value;
    if (value is Duration) return value.inMicroseconds / Duration.microsecondsPerMillisecond;
    return num.tryParse(value.toString()) ?? fallback;
  }
}
