import 'node.dart';

/// Variable-height tidy tree. Sibling contours are local to a single parent,
/// so one stack can be reused by every postorder step.
final class InnerTidyLayout {
  final double parentChildMargin;
  final double peerMargin;
  final _contour = <({int index, double bottom})>[];

  InnerTidyLayout({required this.parentChildMargin, required this.peerMargin});

  void layout(List<TidyNode> nodes) {
    for (final node in nodes) {
      final parent = node.parent;
      node.y = parent == null ? 0 : parent.bottom + parentChildMargin;
    }
    for (var i = nodes.length - 1; i >= 0; i--) {
      _firstWalk(nodes[i]);
    }
    for (final node in nodes) {
      _secondWalk(node);
    }
  }

  void _separate(TidyNode node, int childIndex) {
    final children = node.children;
    TidyNode? leftNode = children[childIndex - 1];
    TidyNode? rightNode = children[childIndex];
    var leftMod = leftNode.modifierToSubtree;
    var rightMod = rightNode.modifierToSubtree;
    final margin = peerMargin;

    while (leftNode != null && rightNode != null) {
      final leftBottom = leftNode.bottom;
      while (_contour.length > 1 && leftBottom > _contour.last.bottom) {
        _contour.removeLast();
      }

      final dist =
          (leftMod + leftNode.relativeX + leftNode.width * 0.5) -
          (rightMod + rightNode.relativeX - rightNode.width * 0.5) +
          margin;
      if (dist > 0) {
        rightMod += dist;
        _moveSubtree(node, childIndex, _contour.last.index, dist);
      }

      final rightBottom = rightNode.bottom;
      if (leftBottom <= rightBottom) {
        final leftKids = leftNode.children;
        if (leftKids.isNotEmpty) {
          leftNode = leftKids.last;
          leftMod += leftNode.modifierToSubtree;
        } else {
          final td = leftNode;
          leftMod += td.modifierThreadRight;
          leftNode = td.threadRight;
        }
      }
      if (leftBottom >= rightBottom) {
        final rightKids = rightNode.children;
        if (rightKids.isNotEmpty) {
          rightNode = rightKids.first;
          rightMod += rightNode.modifierToSubtree;
        } else {
          final td = rightNode;
          rightMod += td.modifierThreadLeft;
          rightNode = td.threadLeft;
        }
      }
    }

    if (leftNode == null && rightNode != null) {
      _setLeftThread(node, childIndex, rightNode, rightMod);
    } else if (leftNode != null && rightNode == null) {
      _setRightThread(node, childIndex, leftNode, leftMod);
    }
  }

  void _setLeftThread(
    TidyNode node,
    int currentIndex,
    TidyNode target,
    double modifier,
  ) {
    final children = node.children;
    final firstTidy = children[0];
    final currentTidy = children[currentIndex];
    final diff =
        modifier - firstTidy.modifierExtremeLeft - firstTidy.modifierToSubtree;

    firstTidy.extremeLeft!
      ..threadLeft = target
      ..modifierThreadLeft = diff;
    firstTidy
      ..extremeLeft = currentTidy.extremeLeft
      ..modifierExtremeLeft =
          currentTidy.modifierExtremeLeft +
          currentTidy.modifierToSubtree -
          firstTidy.modifierToSubtree;
  }

  void _setRightThread(
    TidyNode node,
    int currentIndex,
    TidyNode target,
    double modifier,
  ) {
    final children = node.children;
    final currentTidy = children[currentIndex];
    final diff =
        modifier -
        currentTidy.modifierExtremeRight -
        currentTidy.modifierToSubtree;

    currentTidy.extremeRight!
      ..threadRight = target
      ..modifierThreadRight = diff;
    final previousTidy = children[currentIndex - 1];
    currentTidy
      ..extremeRight = previousTidy.extremeRight
      ..modifierExtremeRight =
          previousTidy.modifierExtremeRight +
          previousTidy.modifierToSubtree -
          currentTidy.modifierToSubtree;
  }

  void _moveSubtree(
    TidyNode node,
    int currentIndex,
    int fromIndex,
    double distance,
  ) {
    final children = node.children;
    final childTidy = children[currentIndex];
    childTidy.modifierToSubtree += distance;

    if (fromIndex != currentIndex - 1) {
      final indexDiff = (currentIndex - fromIndex).toDouble();
      final step = distance / indexDiff;
      children[fromIndex + 1].shiftAcceleration += step;
      childTidy.shiftAcceleration -= step;
      childTidy.shiftChange -= distance - step;
    }
  }

  void _firstWalk(TidyNode node) {
    final children = node.children;
    if (children.isEmpty) {
      node._setExtreme();
      return;
    }

    if (children.length > 1) {
      _contour
        ..clear()
        ..add((index: 0, bottom: children.first.extremeRight!.bottom));
      for (var i = 1; i < children.length; i++) {
        final maxY = children[i].extremeLeft!.bottom;
        _separate(node, i);
        while (_contour.isNotEmpty && _contour.last.bottom <= maxY) {
          _contour.removeLast();
        }
        _contour.add((index: i, bottom: maxY));
      }
    }
    node
      .._positionRoot()
      .._setExtreme();
  }

  void _secondWalk(TidyNode node) {
    final parent = node.parent;
    final nextModSum =
        (parent?.modifierToSubtree ?? 0.0) + node.modifierToSubtree;
    node.modifierToSubtree = nextModSum;
    node.x = node.relativeX + nextModSum;
    final children = node.children;
    if (children.isNotEmpty) {
      var speed = 0.0;
      var delta = 0.0;
      for (var i = 0; i < children.length; i++) {
        final childTidy = children[i];
        speed += childTidy.shiftAcceleration;
        delta += speed + childTidy.shiftChange;
        childTidy
          ..modifierToSubtree += delta
          ..shiftAcceleration = 0
          ..shiftChange = 0;
      }
    }
  }
}

extension _TidyNodeAlgorithm on TidyNode {
  void _setExtreme() {
    if (children.isEmpty) {
      this
        ..extremeLeft = this
        ..extremeRight = this
        ..modifierExtremeLeft = 0
        ..modifierExtremeRight = 0;
      return;
    }

    final first = children.first;
    final last = children.last;
    this
      ..extremeLeft = first.extremeLeft
      ..modifierExtremeLeft =
          first.modifierToSubtree + first.modifierExtremeLeft
      ..extremeRight = last.extremeRight
      ..modifierExtremeRight =
          last.modifierToSubtree + last.modifierExtremeRight;
  }

  void _positionRoot() {
    final first = children.first;
    final firstChildPos = first.relativeX + first.modifierToSubtree;
    final last = children.last;
    final lastChildPos = last.relativeX + last.modifierToSubtree;
    relativeX = (firstChildPos + lastChildPos) * 0.5;
    modifierToSubtree = -relativeX;
  }
}
