import 'dart:collection';

import 'package:collection/collection.dart';
import 'package:graviz/graviz.dart';

final class ValueTracker implements Disposable {
  DataType? _type;

  final _storeMap = SplayTreeMap<Comparable, int>();

  final Map<Object, int> _valueCountMap = {};
  final Map<Object, int> _valueOrderMap = {};
  int _nextOrder = 0;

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

    if (value is num || value is DateTime) {
      final expType = value is num ? DataType.number : DataType.time;
      if (_type != null && _type != expType) {
        logW("数据类型已确定 无法再添加:type=$_type value=$value");
        return;
      }

      if (value is num && (value.isNaN || value.isInfinite)) {
        return;
      }
      _type = expType;
      int c = _storeMap[value] ?? 0;
      c += 1;
      _storeMap[value as Comparable] = c;
      return;
    }

    final expType = value is String ? DataType.string : DataType.other;

    if (_type != null && _type != expType) {
      logW(
        "数据类型已确定无法再添加其它类型数据:当前type：$_type 待添加数据value=$value ${value.runtimeType}",
      );
      return;
    }
    _type = expType;

    final count = _valueCountMap[value] ?? 0;
    _valueCountMap[value] = count + 1;
    _valueOrderMap.putIfAbsent(value, () => _nextOrder++);
    return;
  }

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
    if (value is num || value is DateTime) {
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
      _valueOrderMap.remove(value);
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

    if (_valueCountMap.isNotEmpty) {
      return _valueCountMap.keys.sorted(
        (a, b) => _valueOrderMap[a]!.compareTo(_valueOrderMap[b]!),
      );
    }

    return [];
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

  DataType? get dataType => _type;

  bool get hasType => _type != null;

  bool get isEmpty => _storeMap.isEmpty && _valueCountMap.isEmpty;

  void clear() {
    _storeMap.clear();
    _valueCountMap.clear();
    _valueOrderMap.clear();
    _nextOrder = 0;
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
