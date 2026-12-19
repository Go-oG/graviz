import 'dart:collection';
import 'dart:math' as m;

import 'package:graviz/graviz.dart';

import 'buchheim.dart';

(List<TreeNode<D>>, List<TreeNode<D>>) balanceBranches<D>(
  RectRuntime<D> layout,
  TreeNode<D> root, {
  required bool leafOnly,
  required bool keepOrder,
  bool childCount = false,
}) {
  final children = layout.childrenOf(root);
  final count = children.length;
  if (count == 0) return (<TreeNode<D>>[], <TreeNode<D>>[]);
  if (count == 1) return (<TreeNode<D>>[], <TreeNode<D>>[children.first]);

  final weights = List<int>.filled(count, 0);
  if (childCount) {
    for (var i = 0; i < count; i++) {
      weights[i] = m.max(1, layout.childrenOf(children[i]).length);
    }
  } else {
    final stack = <TreeNode<D>>[];

    for (var i = 0; i < count; i++) {
      if (!leafOnly &&
          layout.layoutDepthLimit == null &&
          (layout.expansionController?.isAllExpanded ?? true)) {
        weights[i] = children[i].descendantCount + 1;
        continue;
      }
      var cnt = 0;
      stack.add(children[i]);
      while (stack.isNotEmpty) {
        final n = stack.removeLast();
        final kids = layout.childrenOf(n);
        if (!leafOnly || kids.isEmpty) cnt++;
        if (kids.isNotEmpty) stack.addAll(kids);
      }
      weights[i] = cnt;
    }
  }

  final indices = List<int>.generate(count, (i) => i, growable: false)
    ..sort((a, b) => weights[b].compareTo(weights[a]));

  final left = <TreeNode<D>>[];
  final right = <TreeNode<D>>[];
  var sumL = 0;
  var sumR = 0;

  for (var i = 0; i < count; i++) {
    final idx = indices[i];
    final w = weights[idx];
    if (sumL <= sumR) {
      left.add(children[idx]);
      sumL += w;
    } else {
      right.add(children[idx]);
      sumR += w;
    }
  }

  if (!keepOrder) return (left, right);

  final leftSet = HashSet<TreeNode<D>>.identity()..addAll(left);
  final leftOrdered = <TreeNode<D>>[];
  final rightOrdered = <TreeNode<D>>[];
  for (var i = 0; i < count; i++) {
    final c = children[i];
    if (leftSet.contains(c)) {
      leftOrdered.add(c);
    } else {
      rightOrdered.add(c);
    }
  }
  return (leftOrdered, rightOrdered);
}
