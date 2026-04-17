import 'package:flutter/foundation.dart';

import '../types.dart';
import 'base_scale.dart';

/// 将离散 domain 映射到离散 range 的顺序尺度
class OrdinalScale<D, R> extends Scale<D, R, D?> {
  Object? unknown;
  Comparator<D>? compare;
  final Map<String, int> domainIndexMap = {};
  final Map<String, int> rangeIndexMap = {};

  List<D>? _sortedDomain;

  static String keyOf(Object? value) {
    if (value is DateTime) return value.toIso8601String();
    return value.toString();
  }

  OrdinalScale({required super.domain, required super.range, this.unknown, this.compare});

  /// 更新配置并清理索引缓存
  void update({List<D>? domain, List<R>? range, Object? unknown, Comparator<D>? compare}) {
    if (domain != null) {
      this.domain = List.unmodifiable(domain);
      domainIndexMap.clear();
      _sortedDomain = null;
    }
    if (range != null) {
      this.range = List.unmodifiable(range);
      rangeIndexMap.clear();
    }
    if (unknown != null) this.unknown = unknown;
    if (compare != null) {
      this.compare = compare;
      domainIndexMap.clear();
      _sortedDomain = null;
    }
  }

  /// domain 被隐式扩展后的回调
  @protected
  void didExtendDomain(D value) {}

  void _clearDomainCache() {
    domainIndexMap.clear();
    _sortedDomain = null;
  }

  int _extendDomain(D value) {
    domain = List<D>.from(domain)..add(value);
    _clearDomainCache();
    didExtendDomain(value);
    final domainList = getDomain();
    _updateIndexMap(domainIndexMap, domainList);
    return domainIndexMap[keyOf(value)] ?? domainList.length - 1;
  }

  void _updateIndexMap<T>(Map<String, int> target, List<T> arr) {
    for (var i = 0; i < arr.length; i += 1) {
      target.putIfAbsent(keyOf(arr[i]), () => i);
    }
  }

  @override
  R? map(D x) {
    final domainList = getDomain();
    if (domainIndexMap.isEmpty) _updateIndexMap(domainIndexMap, domainList);
    var mappedIndex = domainIndexMap[keyOf(x)];
    if (mappedIndex == null) {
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
    if (rangeIndexMap.isEmpty) _updateIndexMap(rangeIndexMap, rangeList);
    final mappedIndex = rangeIndexMap[keyOf(y)];
    if (mappedIndex == null) {
      return unknown is D ? unknown as D : null;
    }
    final domainList = getDomain();
    if (domainList.isEmpty) {
      return unknown is D ? unknown as D : null;
    }
    return domainList[mappedIndex % domainList.length];
  }

  List<D> getDomain() {
    if (_sortedDomain != null) return _sortedDomain!;
    _sortedDomain = compare != null ? (List<D>.from(domain)..sort(compare)) : domain;
    return _sortedDomain!;
  }

  List<R> getRange() => range;

  @override
  ScaleType get scaleType => ScaleType.ordinal;
}
