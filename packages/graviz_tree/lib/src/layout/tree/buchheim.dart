import 'dart:typed_data';

import 'package:graviz/graviz.dart';

import '../../runtime.dart';

typedef RectRuntime<D> = TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr>;

/// Breadth-first numbering makes siblings contiguous. Only numeric scratch
/// buffers survive a layout pass, so a reused layout cannot retain the tree.
final class BuchheimEngine<D> {
  int _capacity = 0;
  late Int32List _parent, _first, _last, _ancestor, _thread, _defaultAncestor;
  late Float64List _prelim, _modifier, _shift, _change;

  void _reserve(int count) {
    if (count > _capacity) {
      _capacity = count + (count >> 1);
      _parent = Int32List(_capacity);
      _first = Int32List(_capacity);
      _last = Int32List(_capacity);
      _ancestor = Int32List(_capacity);
      _thread = Int32List(_capacity);
      _defaultAncestor = Int32List(_capacity);
      _prelim = Float64List(_capacity);
      _modifier = Float64List(_capacity);
      _shift = Float64List(_capacity);
      _change = Float64List(_capacity);
    } else {
      _modifier.fillRange(0, count, 0);
      _shift.fillRange(0, count, 0);
      _change.fillRange(0, count, 0);
    }
    _thread.fillRange(0, count, -1);
  }

  /// Writes the cross-axis position to x, depth to y. The parent index is
  /// available until the next run, for projections such as a mind map.
  int parentOf(int index) => _parent[index];

  List<Rect2LayoutAttr> layout(
    RectRuntime<D> runtime,
    TreeNode<D> root, {
    List<TreeNode<D>>? branches,
    required double Function(
      TreeNode<D>,
      TreeNode<D>,
      Rect2LayoutAttr,
      Rect2LayoutAttr,
    )
    separation,
    void Function(TreeNode<D>, Rect2LayoutAttr)? prepare,
  }) {
    final nodes = [root];
    final attrs = <Rect2LayoutAttr>[];
    for (var i = 0; i < nodes.length; i++) {
      final node = nodes[i];
      final attr = runtime[node];
      prepare?.call(node, attr);
      attrs.add(attr);
      nodes.addAll(
        i == 0 && branches != null ? branches : runtime.childrenOf(node),
      );
    }
    _reserve(nodes.length);
    var next = 1;
    _parent[0] = -1;
    for (var i = 0; i < nodes.length; i++) {
      _ancestor[i] = i;
      final start = next;
      while (next < nodes.length && identical(nodes[next].parent, nodes[i])) {
        _parent[next++] = i;
      }
      _first[i] = _defaultAncestor[i] = next == start ? -1 : start;
      _last[i] = next == start ? -1 : next - 1;
    }
    double distance(int a, int b) =>
        separation(nodes[a], nodes[b], attrs[a], attrs[b]);

    // Left-to-right postorder. Apportion each child before visiting its right sibling.
    var v = 0;
    while (true) {
      while (_first[v] != -1) {
        v = _first[v];
      }
      while (true) {
        final p = _parent[v];
        final first = _first[v];
        var midpoint = 0.0;
        if (first >= 0) {
          var shift = 0.0;
          var change = 0.0;
          for (var w = _last[v]; w >= first; w--) {
            _prelim[w] += shift;
            _modifier[w] += shift;
            change += _change[w];
            shift += _shift[w] + change;
          }
          midpoint = (_prelim[first] + _prelim[_last[v]]) * 0.5;
        }
        if (p >= 0 && v > _first[p]) {
          _prelim[v] = _prelim[v - 1] + distance(v, v - 1);
          if (first >= 0) _modifier[v] = _prelim[v] - midpoint;
          _apportion(v, p, distance);
        } else {
          _prelim[v] = midpoint;
        }
        if (p < 0) break;
        if (v < _last[p]) {
          v++;
          break;
        }
        v = p;
      }
      if (v == 0) break;
    }

    for (var i = 0; i < nodes.length; i++) {
      final offset = i == 0 ? 0.0 : _modifier[_parent[i]];
      _modifier[i] += offset;
      attrs[i]
        ..x = _prelim[i] + offset
        ..y = (nodes[i].depth - root.depth).toDouble();
    }
    return attrs;
  }

  int _left(int v) => _first[v] < 0 ? _thread[v] : _first[v];
  int _right(int v) => _last[v] < 0 ? _thread[v] : _last[v];

  void _apportion(int v, int p, double Function(int, int) distance) {
    var innerRight = v;
    var outerRight = v;
    var innerLeft = v - 1;
    var outerLeft = _first[p];
    var ir = _modifier[innerRight];
    var or = ir;
    var il = _modifier[innerLeft];
    var ol = _modifier[outerLeft];
    while (_right(innerLeft) >= 0 && _left(innerRight) >= 0) {
      innerLeft = _right(innerLeft);
      innerRight = _left(innerRight);
      outerLeft = _left(outerLeft);
      outerRight = _right(outerRight);
      _ancestor[outerRight] = v;
      final shift =
          (_prelim[innerLeft] + il) -
          (_prelim[innerRight] + ir) +
          distance(innerLeft, innerRight);
      if (shift > 0) {
        final candidate = _ancestor[innerLeft];
        final a = _parent[candidate] == p ? candidate : _defaultAncestor[p];
        final delta = shift / (v - a);
        _change[v] -= delta;
        _shift[v] += shift;
        _change[a] += delta;
        _prelim[v] += shift;
        _modifier[v] += shift;
        ir += shift;
        or += shift;
      }
      il += _modifier[innerLeft];
      ir += _modifier[innerRight];
      ol += _modifier[outerLeft];
      or += _modifier[outerRight];
    }
    if (_right(innerLeft) >= 0 && _right(outerRight) < 0) {
      _thread[outerRight] = _right(innerLeft);
      _modifier[outerRight] += il - or;
    }
    if (_left(innerRight) >= 0 && _left(outerLeft) < 0) {
      _thread[outerLeft] = _left(innerRight);
      _modifier[outerLeft] += ir - ol;
      _defaultAncestor[p] = v;
    }
  }
}
