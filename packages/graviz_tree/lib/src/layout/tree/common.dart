import 'package:graviz/graviz.dart';

///TreeInnerLayoutNode
class TreeInnerNode<D> {
  final TreeNode<D> node;
  final TreeInnerNode<D>? parent;
  final int index;
  List<TreeInnerNode<D>> children = [];
  late TreeInnerNode<D> ancestor;
  TreeInnerNode<D>? thread;

  double prelim = 0.0;
  double modifier = 0.0;
  double change = 0.0;
  double shift = 0.0;

  double x = 0;
  int depth = 0;

  TreeInnerNode({
    required this.parent,
    required this.node,
    required this.index,
  }) {
    ancestor = this;
  }

  TreeInnerNode<D>? get leftSibling {
    final p = parent;
    if (p == null) return null;
    if (index <= 0) return null;
    return p.children[index - 1];
  }
}

enum TreeFitMode { stretch, contain, none }
