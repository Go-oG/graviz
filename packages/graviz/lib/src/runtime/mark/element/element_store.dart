import 'dart:collection';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

abstract class ElementStore {
  final Fun2<Element, Rect> boxFun;

  _ElementList? _valuesCache;

  List<LeafElement>? _markElementsCache;

  Rect? _searchRect;
  _ElementList? _searchCache;
  int _revision = 0;

  /// 元素增删或几何边界更新时递增，用于交互索引等派生缓存失效判定
  int get revision => _revision;

  ElementStore({required this.boxFun});

  Rect? getBounds(MarkElement value);

  int get elementAllCount;

  /// 元素集合未变时复用展开后的叶节点列表
  List<LeafElement> markElements() {
    final cached = _markElementsCache;
    if (cached != null) return cached;
    final list = <LeafElement>[];
    for (var e in values()) {
      if (e is LeafElement) {
        list.add(e);
        continue;
      }
      if (e is ElementGroup) {
        list.addAll(e.elementList);
      }
    }
    return _markElementsCache = UnmodifiableListView(list);
  }

  _ElementList get _values => _valuesCache ??= _ElementList(readValues());

  /// 返回只读快照，仅在元素增删时重新创建
  List<Element> values() => _values.values;

  /// 复用全部元素列表，排序时读取最新绘制顺序
  List<Element> sortedValues() => _values.sorted();

  @protected
  List<Element> readValues();

  /// 缓存最近一次绘制或命中查询，返回只读列表
  List<Element> searchSorted(Rect rect) {
    if (_searchRect != rect || _searchCache == null) {
      _searchCache = _ElementList(search(rect));
      _searchRect = rect;
    }
    return _searchCache!.sorted();
  }

  /// 几何更新仅清除范围查询，元素增删同时清除遍历缓存
  @protected
  void invalidateCache({bool elementsChanged = true}) {
    _revision++;
    _searchRect = null;
    _searchCache = null;
    if (elementsChanged) {
      _valuesCache = null;
      _markElementsCache = null;
    }
  }

  List<Element> search(Rect rect);

  Element? searchOnly(Rect rect, bool Function(Element node) testFun);

  bool hasValueInRange(Rect rect);

  void add(Element value);

  void addAll(Iterable<Element> data);

  void update(Element value);

  void clear();

  void remove(Element item);

  void removeAll(Iterable<Element> items);
}

class RTreeStore extends ElementStore {
  late RTree<Element> tree;

  RTreeStore() : super(boxFun: (e) => e is MarkElement ? e.paintBounds : e.boundary.asRect) {
    tree = RTree(boxFun, maxEntries: 16);
  }

  @override
  void add(Element value) {
    invalidateCache();
    tree.add(value);
  }

  @override
  void addAll(Iterable<Element> data) {
    invalidateCache();
    tree.addAll(data);
  }

  @override
  List<Element> readValues() => tree.all().toList();

  @override
  void clear() {
    invalidateCache();
    tree.clear();
  }

  @override
  Rect? getBounds(MarkElement value) => tree.getBounds(value);

  @override
  bool hasValueInRange(Rect rect) => tree.hasCollides(rect);

  @override
  void remove(Element item) {
    invalidateCache();
    tree.remove(item);
  }

  @override
  void removeAll(Iterable<Element> items) {
    invalidateCache();
    tree.removeAll(items);
  }

  @override
  List<Element> search(Rect rect) => tree.search(rect);

  @override
  Element? searchOnly(Rect rect, bool Function(Element node) testFun) {
    return tree.searchSingle(rect, testFun);
  }

  @override
  void update(Element value) {
    invalidateCache(elementsChanged: tree.getBounds(value) == null || value is ElementGroup);
    tree.update(value);
  }

  @override
  int get elementAllCount => tree.allCount;
}

class HashGridStore extends ElementStore {
  late final HashGrid2D<Element> grid;

  HashGridStore() : super(boxFun: (e) => e is MarkElement ? e.paintBounds : e.boundary.asRect) {
    grid = HashGrid2D(idFun: (e) => e.hashGridKey, boxFun: boxFun);
  }

  @override
  void add(Element value) {
    invalidateCache();
    grid.insert(value);
  }

  @override
  void addAll(Iterable<Element> data) {
    invalidateCache();
    for (var v in data) {
      grid.insert(v);
    }
  }

  @override
  List<Element> readValues() => grid.values;

  @override
  void clear() {
    invalidateCache();
    grid.clear();
  }

  @override
  Rect? getBounds(Element value) => grid.getBoxById(grid.idFun(value));

  @override
  bool hasValueInRange(Rect rect) =>
      _shouldScan(rect) ? searchOnly(rect, (_) => true) != null : grid.hasValueInRange(rect);

  @override
  void remove(Element item) {
    invalidateCache();
    grid.remove(item);
  }

  @override
  void removeAll(Iterable<Element> items) {
    invalidateCache();
    for (var v in items) {
      grid.remove(v);
    }
  }

  @override
  List<Element> search(Rect rect) {
    if (_shouldScan(rect)) {
      // 极小缩放下改为扫描已有元素，避免遍历大量空网格
      return values().where((e) => !rect.isFinite || grid.getBoxById(grid.idFun(e))!.overlaps(rect)).toList();
    }
    return grid.search(rect);
  }

  @override
  Element? searchOnly(Rect rect, bool Function(Element node) testFun) {
    if (_shouldScan(rect)) {
      for (final value in values()) {
        if ((!rect.isFinite || grid.getBoxById(grid.idFun(value))!.overlaps(rect)) && testFun(value)) return value;
      }
      return null;
    }
    Element? result;
    grid.searchWith(rect, (value) {
      if (result == null && testFun(value)) result = value;
    });
    return result;
  }

  bool _shouldScan(Rect rect) {
    final cellCount = (rect.width / grid.cellSize + 2) * (rect.height / grid.cellSize + 2);
    return !rect.isFinite || cellCount > grid.length * 4 + 256;
  }

  @override
  void update(Element value) {
    invalidateCache(elementsChanged: !grid.containsId(grid.idFun(value)) || value is ElementGroup);
    grid.update(value);
  }

  @override
  int get elementAllCount => grid.length;
}

/// 保存可排序列表及其只读视图，按 drawOrderVersion 缓存排序结果，避免重复排序
final class _ElementList {
  final List<Element> _items;
  late final List<Element> values = UnmodifiableListView(_items);
  int _sortedVersion = -1;

  _ElementList(this._items);

  List<Element> sorted() {
    final currentVersion = Element.drawOrderVersion;
    if (_sortedVersion != currentVersion) {
      if (_items.length > 1) {
        _items.sort((a, b) => a.drawOrder.compareTo(b.drawOrder));
      }
      _sortedVersion = currentVersion;
    }
    return values;
  }
}
