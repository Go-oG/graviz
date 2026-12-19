import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

/// A packed bounding volume hierarchy for static trees. Preorder already puts
/// nearby branches together. Grouping consecutive items avoids sorting and a
/// separate R-tree node for every single vertex and edge.
class TreeElementStore extends ElementStore {
  static const _fanout = 16;
  final _slots = HashMap<Element, int>.identity();
  final _items = <Element>[];
  final _bounds = <Rect>[];
  final _levels = <List<Rect>>[];

  TreeElementStore()
    : super(
        boxFun: (e) => e is MarkElement ? e.paintBounds : e.boundary.asRect,
      );

  @override
  int get elementAllCount => _items.length;

  @override
  List<Element> readValues() => List.of(_items);

  @override
  Rect? getBounds(MarkElement value) {
    final slot = _slots[value];
    return slot == null ? null : _bounds[slot];
  }

  static Rect _union(List<Rect> boxes, int start) {
    final first = boxes[start];
    var l = first.left, t = first.top, r = first.right, b = first.bottom;
    final end = math.min(start + _fanout, boxes.length);
    for (var i = start + 1; i < end; i++) {
      final box = boxes[i];
      if (box.left < l) l = box.left;
      if (box.top < t) t = box.top;
      if (box.right > r) r = box.right;
      if (box.bottom > b) b = box.bottom;
    }
    return Rect.fromLTRB(l, t, r, b);
  }

  void _build() {
    if (_levels.isNotEmpty) return;
    _levels.add(_bounds);
    while (_levels.last.length > _fanout) {
      final children = _levels.last;
      _levels.add([
        for (var i = 0; i < children.length; i += _fanout) _union(children, i),
      ]);
    }
  }

  @override
  void update(Element value) {
    final index = _slots[value];
    if (index == null) {
      add(value);
      return;
    }
    final next = boxFun(value);
    if (next == _bounds[index]) return;
    invalidateCache(elementsChanged: false);
    _bounds[index] = next;
    var slot = index;
    for (var depth = 1; depth < _levels.length; depth++) {
      slot ~/= _fanout;
      final box = _union(_levels[depth - 1], slot * _fanout);
      if (_levels[depth][slot] == box) break;
      _levels[depth][slot] = box;
    }
  }

  @override
  void addAll(Iterable<Element> data) {
    invalidateCache();
    _levels.clear();
    for (final value in data) {
      final index = _slots[value];
      if (index == null) {
        _slots[value] = _items.length;
        _items.add(value);
        _bounds.add(boxFun(value));
      } else {
        _bounds[index] = boxFun(value);
      }
    }
    _build();
  }

  @override
  void add(Element value) {
    if (_slots.containsKey(value)) return update(value);
    invalidateCache();
    _levels.clear();
    _slots[value] = _items.length;
    _items.add(value);
    _bounds.add(boxFun(value));
  }

  @override
  void remove(Element item) {
    final slot = _slots.remove(item);
    if (slot == null) return;
    invalidateCache();
    _levels.clear();
    final last = _items.removeLast();
    final rect = _bounds.removeLast();
    if (slot < _items.length) {
      _items[slot] = last;
      _slots[last] = slot;
      _bounds[slot] = rect;
    }
  }

  @override
  void removeAll(Iterable<Element> items) => items.forEach(remove);

  @override
  void clear() {
    invalidateCache();
    _levels.clear();
    _bounds.clear();
    _items.clear();
    _slots.clear();
  }

  // At most log16(N) levels even for a chain. Inclusive bounds match RTree.
  Element? _find(
    int depth,
    int start,
    Rect rect,
    List<Element>? hits,
    bool Function(Element)? test,
  ) {
    final level = _levels[depth];
    final end = math.min(level.length, start + _fanout);
    for (var i = start; i < end; i++) {
      final b = level[i];
      if (b.left > rect.right ||
          b.right < rect.left ||
          b.top > rect.bottom ||
          b.bottom < rect.top) {
        continue;
      }
      if (depth == 0) {
        final item = _items[i];
        if (hits != null) {
          hits.add(item);
        } else if (test == null || test(item)) {
          return item;
        }
      } else {
        final item = _find(depth - 1, i * _fanout, rect, hits, test);
        if (item != null) return item;
      }
    }
    return null;
  }

  @override
  List<Element> search(Rect rect) {
    _build();
    final hits = <Element>[];
    _find(_levels.length - 1, 0, rect, hits, null);
    return hits;
  }

  @override
  Element? searchOnly(Rect rect, bool Function(Element node) testFun) {
    _build();
    return _find(_levels.length - 1, 0, rect, null, testFun);
  }

  @override
  bool hasValueInRange(Rect rect) {
    _build();
    return _find(_levels.length - 1, 0, rect, null, null) != null;
  }
}
