import 'dart:math';

import 'node.dart';

abstract interface class Layout {
  void layout(TidyNode root);

  void partialLayout(TidyNode root, List<TidyNode> changed);

  double get parentChildMargin;

  double get peerMargin;
}

final class BoundingBox {
  BoundingBox({this.totalWidth = 0, this.totalHeight = 0});

  double totalWidth;
  double totalHeight;

  BoundingBox clone() {
    return BoundingBox(totalWidth: totalWidth, totalHeight: totalHeight);
  }
}

final class BasicLayout implements Layout {
  BasicLayout({required this.parentChildMargin, required this.peerMargin});

  @override
  final double parentChildMargin;

  @override
  final double peerMargin;

  @override
  void layout(TidyNode root) {
    root.preOrderTraversal((node) {
      node
        ..tidy = null
        ..x = 0
        ..y = 0
        ..relativeX = 0
        ..relativeY = 0;
    });

    root.postOrderTraversal(_updateMeta);

    root.preOrderTraversal((node) {
      final parent = node.parent;
      if (parent != null) {
        node
          ..x = parent.x + node.relativeX
          ..y = parent.y + node.relativeY;
      }
    });
  }

  @override
  void partialLayout(TidyNode root, List<TidyNode> changed) {
    layout(root);
  }

  void _updateMeta(TidyNode node) {
    final bbox = node.bbox
      ..totalHeight = node.height
      ..totalWidth = node.width;

    final children = node.children;
    if (children.isEmpty) {
      return;
    }

    var tempX = 0.0;
    var maxHeight = 0.0;
    final childRelY = node.height + parentChildMargin;
    for (var i = 0; i < children.length; i++) {
      final child = children[i];
      final childBbox = child.bbox;
      child
        ..relativeY = childRelY
        ..relativeX = tempX + childBbox.totalWidth * 0.5;
      tempX += childBbox.totalWidth + peerMargin;
      if (childBbox.totalHeight > maxHeight) {
        maxHeight = childBbox.totalHeight;
      }
    }

    final childrenWidth = tempX - peerMargin;
    final shiftX = -childrenWidth * 0.5;
    for (var i = 0; i < children.length; i++) {
      children[i].relativeX += shiftX;
    }

    bbox
      ..totalWidth = max(childrenWidth, node.width)
      ..totalHeight = childRelY + maxHeight;
  }
}
