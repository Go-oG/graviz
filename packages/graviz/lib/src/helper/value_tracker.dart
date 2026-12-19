import 'dart:collection';

import 'package:graviz/graviz.dart';

final class ValueTracker implements Disposable {
  DataType? _type;

  final _storeMap = SplayTreeMap<Comparable, int>();

  // Dart 的普通 Map 已按插入顺序遍历。分类域中的数字、时间也遵循首次出现顺序。
  final Map<Object, int> _valueCountMap = {};
  final bool ordered;

  ValueTracker({this.ordered = false});

  void add(Object? value) {
    if (value == null) {
      return;
    }
    if (value is Iterable) {
      for (final v in value) {
        add(v);
      }
      return;
    }

    if (value is num && !value.isFinite) return;
    final type = switch (value) {
      num() => DataType.number,
      DateTime() => DataType.time,
      String() => DataType.string,
      _ => DataType.other,
    };
    if (!ordered && _type != null && _type != type) {
      logW("数据类型已确定 无法再添加:type=$_type value=$value");
      return;
    }
    _type ??= type;
    if (!ordered && type.isContinue) {
      _storeMap.update(value as Comparable, _increment, ifAbsent: _one);
    } else {
      _valueCountMap.update(value, _increment, ifAbsent: _one);
    }
  }

  static int _increment(int count) => count + 1;
  static int _one() => 1;

  void addAll(List<dynamic>? list) {
    if (list == null) {
      return;
    }
    for (var v in list) {
      add(v);
    }
  }

  void remove(Object? value) {
    if (value == null) {
      return;
    }
    if (value is Iterable) {
      for (final v in value) {
        remove(v);
      }
      return;
    }
    if (!ordered && (value is num || value is DateTime)) {
      if (value is num ? _type != DataType.number : _type != DataType.time) return;
      int? c = _storeMap[value];
      if (c == null) {
        return;
      }
      c -= 1;
      if (c <= 0) {
        _storeMap.remove(value);
      } else {
        _storeMap[value as Comparable] = c;
      }
      _resetTypeIfEmpty();
      return;
    }
    int? c = _valueCountMap[value];
    if (c == null) {
      return;
    }
    c -= 1;
    if (c <= 0) {
      _valueCountMap.remove(value);
    } else {
      _valueCountMap[value] = c;
    }
    _resetTypeIfEmpty();
    return;
  }

  void update(Object oldValue, Object? newValue) {
    remove(oldValue);
    add(newValue);
  }

  List<Object> get values {
    if (_storeMap.isNotEmpty) {
      List<Object> resultList = [];
      resultList.add(_storeMap.firstKey()!);
      resultList.add(_storeMap.lastKey()!);
      return resultList;
    }

    return _valueCountMap.keys.toList();
  }

  /// 对数轴忽略非正数。最小正数可能位于整个数据集的内部。
  num? get minPositive {
    if (_type != DataType.number || _storeMap.isEmpty) return null;
    return _storeMap.firstKeyAfter(0) as num?;
  }

  /// 分位数需要保留每个值的出现次数。
  void forEachSample(void Function(Object value) action) {
    void visit(Object value, int count) {
      for (var i = 0; i < count; i++) {
        action(value);
      }
    }

    _storeMap.forEach(visit);
    _valueCountMap.forEach(visit);
  }

  void forEachValue(void Function(Object value) action) {
    if (_storeMap.isNotEmpty) {
      action(_storeMap.firstKey()!);
      action(_storeMap.lastKey()!);
      return;
    }

    if (_valueCountMap.isNotEmpty) {
      for (final value in _valueCountMap.keys) {
        action(value);
      }
    }
  }

  /// 映射前检测直接视觉值，首个不匹配的分类即可结束遍历。
  bool everyValue(bool Function(Object value) test) {
    if (_storeMap.isEmpty) return _valueCountMap.keys.every(test);
    return test(_storeMap.firstKey()!) && test(_storeMap.lastKey()!);
  }

  DataType? get dataType => _type;

  bool get hasType => _type != null;

  bool get isEmpty => _storeMap.isEmpty && _valueCountMap.isEmpty;

  void clear() {
    _storeMap.clear();
    _valueCountMap.clear();
    _type = null;
  }

  void _resetTypeIfEmpty() {
    if (_storeMap.isEmpty && _valueCountMap.isEmpty) {
      _type = null;
    }
  }

  @override
  void dispose() {
    clear();
  }
}
