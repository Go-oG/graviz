import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';
import 'package:quiver/collection.dart';

typedef DataTable = List<DataRow>;

abstract class BasicData with FreezeMixin {
  final Map<String, Object?> _base = {};

  Map<String, Object?> get values => Map.unmodifiable(_base);

  void set(Object dim, Object? data) {
    checkFreeze();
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
    checkFreeze();
    return _base.remove(keyOf(key));
  }

  void removeWhere(bool Function(String key, Object? value) test) {
    checkFreeze();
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
    checkFreeze();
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
  final List<Object> rawData;

  final int index;

  DataRow({this.rawData = const [], required this.index});

  DataRow.of({Object? rawData, required this.index})
    : rawData = rawData == null ? [] : [rawData];

  Object? get firstRawDataOf => rawData.isEmpty ? null : rawData.first;

  ///提取和位置相关的数据，返回结果已经是拍扁了的惰性序列
  Iterable<Object?> resolvePosValues(bool isPosX) sync* {
    final k = isPosX ? Dim.x : Dim.y;
    final k0 = isPosX ? Dim.x0 : Dim.y0;
    final k1 = isPosX ? Dim.x1 : Dim.y1;

    bool has(Dim dim) => containsKey(dim.name);

    if (has(k0) && has(k1)) {
      yield* _flattenValues(get(k0));
      yield* _flattenValues(get(k1));
      return;
    }

    if (has(k0) && has(k)) {
      yield* _flattenValues(get(k0));
      yield* _flattenValues(get(k));
      return;
    }

    if (has(k) && has(k1)) {
      yield* _flattenValues(get(k));
      yield* _flattenValues(get(k1));
      return;
    }

    if (has(k)) {
      yield* _flattenValues(get(k));
      return;
    }

    if (has(k0)) {
      yield* _flattenValues(get(k0));
      return;
    }

    if (has(k1)) {
      yield* _flattenValues(get(k1));
    }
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
