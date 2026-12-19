import 'package:flutter/foundation.dart';

import '../types.dart';
import 'base_scale.dart';

/// 将离散 domain 映射到离散 range 的顺序尺度
class OrdinalScale<D, R> extends Scale<D, R, D?> {
  Object? unknown;
  Comparator<D>? compare;
  final Map<Object?, int> _domainIndexMap = {};
  final Map<Object?, int> _rangeIndexMap = {};

  List<D>? _sortedDomain;

  static Object? keyOf(Object? value) => value;

  int indexOfDomain(Object? x) {
    if (_domainIndexMap.isEmpty) _updateIndexMap(_domainIndexMap, getDomain());
    return _domainIndexMap[x] ?? -1;
  }

  OrdinalScale({
    required super.domain,
    required super.range,
    this.unknown,
    this.compare,
  });

  /// 更新配置并清理索引缓存
  void update({
    List<D>? domain,
    List<R>? range,
    Object? unknown,
    Comparator<D>? compare,
  }) {
    if (domain != null) {
      setDomain(domain);
      _clearDomainCache();
    }
    if (range != null) {
      setRange(range);
      _rangeIndexMap.clear();
    }
    if (unknown != null) this.unknown = unknown;
    if (compare != null) {
      this.compare = compare;
      _clearDomainCache();
    }
  }

  /// domain 被隐式扩展后的回调
  @protected
  void didExtendDomain(D value) {}

  void _clearDomainCache() {
    _domainIndexMap.clear();
    _sortedDomain = null;
  }

  int _extendDomain(D value) {
    setDomain([...domain, value]);
    _clearDomainCache();
    didExtendDomain(value);
    return indexOfDomain(value);
  }

  void _updateIndexMap<T>(Map<Object?, int> target, List<T> arr) {
    for (var i = 0; i < arr.length; i += 1) {
      target[arr[i]] ??= i;
    }
  }

  @override
  R? map(D x) {
    var mappedIndex = indexOfDomain(x);
    if (mappedIndex < 0) {
      if (unknown != defaultUnknown) {
        return unknown is R ? unknown as R : null;
      }
      mappedIndex = _extendDomain(x);
    }
    final rangeList = getRange();
    if (rangeList.isEmpty) {
      return unknown == defaultUnknown || unknown is! R ? null : unknown as R;
    }
    return rangeList[mappedIndex % rangeList.length];
  }

  @override
  D? invert(R y) {
    final rangeList = getRange();
    if (_rangeIndexMap.isEmpty) _updateIndexMap(_rangeIndexMap, rangeList);
    final mappedIndex = _rangeIndexMap[y];
    if (mappedIndex == null) {
      return unknown != defaultUnknown && unknown is D ? unknown as D : null;
    }
    final domainList = getDomain();
    if (domainList.isEmpty) {
      return unknown != defaultUnknown && unknown is D ? unknown as D : null;
    }
    return domainList[mappedIndex % domainList.length];
  }

  List<D> getDomain() {
    if (_sortedDomain != null) return _sortedDomain!;
    _sortedDomain = compare != null
        ? List<D>.unmodifiable(List<D>.of(domain)..sort(compare))
        : domain;
    return _sortedDomain!;
  }

  List<R> getRange() => range;

  @override
  ScaleType get scaleType => ScaleType.ordinal;
}
