import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';
import 'package:quiver/collection.dart';

typedef DataTable = List<DataRow>;

abstract class BasicData with FreezeMixin {
  late final Map<String, Object?> _base = {};

  Map<String, Object?> get values => Map.unmodifiable(_base);

  void _beforeWrite() => checkFreeze();

  void set(Object dim, Object? data) {
    _beforeWrite();
    final key = keyOf(dim);
    if (illegalKey().contains(key)) {
      throw IllegalArgumentException("违法参数:$dim");
    }
    _base[key] = data;
  }

  Object? get(Object? dim) {
    final key = keyOf(dim);
    if (illegalKey().contains(key)) {
      throw IllegalArgumentException("违法参数:$dim");
    }
    return _base[key];
  }

  T? getAs<T>(Object? dim) {
    final value = get(dim);
    if (value == null) {
      return null;
    }
    if (value is num) {
      if (T == int) {
        return value.toInt() as T;
      }
      if (T == double) {
        return value.toDouble() as T;
      }
    }
    if (value is T) {
      return value as T;
    }

    throw ArgumentError("$dim should be $T, but it's ${value.runtimeType}");
  }

  Object? operator [](Object? key) => get(key);

  void operator []=(Object key, Object? value) => set(key, value);

  Object? remove(Object? key) {
    _beforeWrite();
    return _base.remove(keyOf(key));
  }

  void removeWhere(bool Function(String key, Object? value) test) {
    _beforeWrite();
    _base.removeWhere(test);
  }

  bool hasValue(Object? key, {bool allowNullValue = false}) {
    if (allowNullValue) {
      return containsKey(key);
    }
    return get(key) != null;
  }

  bool containsKey(Object? key) => _base.containsKey(keyOf(key));

  void clear() {
    _beforeWrite();
    _base.clear();
  }

  Iterable<MapEntry<String, Object?>> get entries => _base.entries;

  Iterable<String> get keys => _base.keys;

  double? getNumber(
    Object? key, {
    bool allowDate = true,
    bool allowNaN = false,
  }) {
    final value = get(key);
    if (value is num) {
      final d = value.toDouble();
      if (allowNaN) {
        return d;
      }
      return d.isFinite ? d : null;
    }
    if (value is DateTime && allowDate) {
      return value.millisecondsSinceEpoch.toDouble();
    }
    return null;
  }

  List<double> getNumbers(
    List<Object> keys, {
    bool allowDate = true,
    bool allowNaN = false,
  }) {
    List<double> result = [];
    for (final key in keys) {
      final value = getNumber(key, allowDate: allowDate, allowNaN: allowNaN);
      if (value != null) result.add(value);
    }
    return result;
  }

  bool contentEquals(BasicData data) => mapsEqual(_base, data._base);

  @protected
  static String keyOf(Object? key) {
    if (key is Dim) {
      return key.name;
    }
    if (key is String) {
      return key;
    }
    logW("异常输入:$key");
    return '';
  }

  Set<String> illegalKey() => const {};

  @override
  String toString() {
    List<String> keys = _base.keys.toList()..sort();
    StringBuffer buffer = StringBuffer();
    for (var key in keys) {
      buffer.write("$key:${_base[key]},");
    }
    return buffer.toString();
  }
}

///通用的数据结构
///存储是按照键值对来存储的，对于Dim维度的数据也是通过名字来进行映射的，因此需要注意数据被覆盖的风险
final class DataRow extends BasicData {
  final int index;
  Object? _single;
  List<Object>? _rawData;

  DataRow({List<Object> rawData = const [], required this.index}) : _rawData = rawData;

  DataRow.of({Object? rawData, required this.index}) : _single = rawData;

  /// 单行编码时直接保留原始对象，只有需要行列表的调用方才触发分配。
  List<Object> get rawData {
    final rows = _rawData;
    if (rows != null) return rows;
    final value = _single;
    _single = null;
    return _rawData = value == null ? [] : [value];
  }

  Object? get firstRawDataOf => _rawData?.firstOrNull ?? _single;

  // 只有真正改写字段的 PreBuild 变换才需要额外的行副本。
  DataRow? _beforeTransform;

  @internal
  void beginTransform() => _beforeTransform = this;

  @override
  void _beforeWrite() {
    super._beforeWrite();
    if (!identical(_beforeTransform, this)) return;
    final copy = DataRow(rawData: rawData, index: index);
    copy._base.addAll(_base);
    _beforeTransform = copy;
  }

  @internal
  DataRow endTransform() {
    final original = _beforeTransform!;
    _beforeTransform = null;
    return original;
  }

  @internal
  bool hasPositionBounds(bool isPosX) => containsKey(isPosX ? Dim.x0 : Dim.y0) || containsKey(isPosX ? Dim.x1 : Dim.y1);

  /// 可变行延迟到遍历时读值，冻结后的单坐标直接返回，省去嵌套迭代器。
  Iterable<Object?> resolvePosValues(bool isPosX) {
    if (isFreeze && !hasPositionBounds(isPosX)) {
      final value = get(isPosX ? Dim.x : Dim.y);
      if (value == null) return const [];
      return value is Iterable ? _flattenValues(value) : [value];
    }
    return _positionValues(isPosX);
  }

  /// 两端都存在时优先使用区间，否则按起点、主值、终点的顺序取值。
  Iterable<Object?> _positionValues(bool isPosX) sync* {
    final key = isPosX ? Dim.x : Dim.y;
    final start = isPosX ? Dim.x0 : Dim.y0;
    final end = isPosX ? Dim.x1 : Dim.y1;
    final hasStart = containsKey(start);
    final hasEnd = containsKey(end);
    if (hasStart) yield* _flattenValues(get(start));
    if (!hasStart || !hasEnd) yield* _flattenValues(get(key));
    if (hasEnd) yield* _flattenValues(get(end));
  }

  static Iterable<Object?> _flattenValues(Object? value) sync* {
    if (value == null) {
      return;
    }
    if (value is Iterable) {
      for (final item in value) {
        yield* _flattenValues(item);
      }
      return;
    }
    yield value;
  }

  @override
  String toString() {
    String s = super.toString();
    return "DataRow: index=$index $s";
  }
}
