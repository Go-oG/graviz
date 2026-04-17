import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

final class LayoutBounds {
  double left = double.infinity;
  double right = double.negativeInfinity;
  double top = double.infinity;
  double bottom = double.negativeInfinity;

  bool get isValid => left.isFinite && right.isFinite && top.isFinite && bottom.isFinite;

  double get width => right - left;

  double get height => bottom - top;

  void includeRect({required double left, required double top, required double right, required double bottom}) {
    this.left = math.min(this.left, left);
    this.right = math.max(this.right, right);
    this.top = math.min(this.top, top);
    this.bottom = math.max(this.bottom, bottom);
  }

  void includeRect2(Rect2LayoutAttr attr) {
    includeRect(left: attr.left, top: attr.top, right: attr.right, bottom: attr.bottom);
  }
}

LayoutBounds rect2LayoutBounds<T>(Iterable<T> nodes, Rect2LayoutAttr Function(T node) attrOf) {
  final bounds = LayoutBounds();
  for (final node in nodes) {
    bounds.includeRect2(attrOf(node));
  }
  return bounds;
}

List<TreeNode<D>> treeNodeList<D>(Tree<D> tree, {bool breadthFirst = false}) {
  final nodes = <TreeNode<D>>[];

  VisitResult visitor(TreeNode<D> node) {
    nodes.add(node);
    return VisitResult.continueVisit;
  }

  if (breadthFirst) {
    tree.visitBFS(visitor);
  } else {
    tree.visit(visitor);
  }
  return nodes;
}

void fitRect2Attrs({
  required List<Rect2LayoutAttr> attrs,
  required Size viewSize,
  required TreeFitMode fitMode,
  double padding = 0,
}) {
  if (attrs.isEmpty) return;

  var left = double.infinity;
  var right = double.negativeInfinity;
  var top = double.infinity;
  var bottom = double.negativeInfinity;
  for (var i = 0; i < attrs.length; i++) {
    final attr = attrs[i];
    final hw = attr.width * 0.5;
    final hh = attr.height * 0.5;
    final l = attr.x - hw;
    final r = attr.x + hw;
    final t = attr.y - hh;
    final b = attr.y + hh;
    if (l < left) left = l;
    if (r > right) right = r;
    if (t < top) top = t;
    if (b > bottom) bottom = b;
  }
  if (!left.isFinite || !right.isFinite || !top.isFinite || !bottom.isFinite) return;

  final pad = padding < 0 ? 0.0 : padding;
  final spanW = math.max(1e-9, right - left);
  final spanH = math.max(1e-9, bottom - top);
  final availW = math.max(0.0, viewSize.width - 2 * pad);
  final availH = math.max(0.0, viewSize.height - 2 * pad);

  var sx = 1.0;
  var sy = 1.0;
  switch (fitMode) {
    case TreeFitMode.stretch:
      sx = availW / spanW;
      sy = availH / spanH;
      break;
    case TreeFitMode.contain:
      final s = math.min(availW / spanW, availH / spanH);
      sx = s;
      sy = s;
      break;
    case TreeFitMode.none:
      break;
  }

  final usedW = spanW * sx;
  final usedH = spanH * sy;
  final offX = pad + (availW - usedW) / 2.0 - left * sx;
  final offY = pad + (availH - usedH) / 2.0 - top * sy;

  for (var i = 0; i < attrs.length; i++) {
    final attr = attrs[i];
    attr.x = attr.x * sx + offX;
    attr.y = attr.y * sy + offY;
    attr.width *= sx;
    attr.height *= sy;
  }
}

void fitRect2Layout<T>({
  required Iterable<T> nodes,
  required Rect2LayoutAttr Function(T node) attrOf,
  required Size viewSize,
  required TreeFitMode fitMode,
  double padding = 0,
}) {
  final attrs = <Rect2LayoutAttr>[];
  for (final node in nodes) {
    attrs.add(attrOf(node));
  }
  fitRect2Attrs(attrs: attrs, viewSize: viewSize, fitMode: fitMode, padding: padding);
}

void fitTreeRect2Layout<D>({
  required Tree<D> tree,
  required Rect2LayoutAttr Function(TreeNode<D> node) attrOf,
  required Size viewSize,
  required TreeFitMode fitMode,
  double padding = 0,
  bool breadthFirst = false,
}) {
  final root = tree.root;
  if (root == null) return;
  final attrs = <Rect2LayoutAttr>[];
  final stack = <TreeNode<D>>[root];
  while (stack.isNotEmpty) {
    final node = stack.removeLast();
    attrs.add(attrOf(node));
    final children = node.children;
    for (var i = children.length - 1; i >= 0; i--) {
      stack.add(children[i]);
    }
  }
  fitRect2Attrs(attrs: attrs, viewSize: viewSize, fitMode: fitMode, padding: padding);
}
