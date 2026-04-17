import 'dart:math';

import 'layout.dart';
import 'node.dart';

final class InnerTidyLayout implements Layout {
  InnerTidyLayout({required this.parentChildMargin, required this.peerMargin}) : _isLayered = false;

  InnerTidyLayout.layered({required this.parentChildMargin, required this.peerMargin}) : _isLayered = true;

  @override
  final double parentChildMargin;

  @override
  final double peerMargin;

  final bool _isLayered;
  final List<double> _depthToY = [];
  final List<double> _maxParentHeightByDepth = [];

  @override
  void layout(TidyNode root) {
    if (!_isLayered) {
      _initAndSetYUnlayered(root);
      _firstWalk(root, 0, false);
    } else {
      _initAndComputeLayeredY(root);
      _firstWalk(root, 0, true);
    }
    _secondWalk(root, 0);
  }

  @override
  void partialLayout(TidyNode root, List<TidyNode> changed) {
    layout(root);
  }

  void _initAndSetYUnlayered(TidyNode root) {
    final stack = <TidyNode>[root];
    final margin = parentChildMargin;
    while (stack.isNotEmpty) {
      final node = stack.removeLast();
      _initNode(node);
      final parent = node.parent;
      node.y = parent == null ? 0.0 : parent.bottom + margin;
      final kids = node.children;
      for (var i = kids.length - 1; i >= 0; i -= 1) {
        stack.add(kids[i]);
      }
    }
  }

  void _initAndComputeLayeredY(TidyNode root) {
    _maxParentHeightByDepth.clear();
    final nodeStack = <TidyNode>[root];
    final depthStack = <int>[0];
    while (nodeStack.isNotEmpty) {
      final node = nodeStack.removeLast();
      final depth = depthStack.removeLast();
      _initNode(node);
      final kids = node.children;
      if (kids.isNotEmpty) {
        while (depth >= _maxParentHeightByDepth.length) {
          _maxParentHeightByDepth.add(double.negativeInfinity);
        }
        if (node.height > _maxParentHeightByDepth[depth]) {
          _maxParentHeightByDepth[depth] = node.height;
        }
        final nextDepth = depth + 1;
        for (var i = kids.length - 1; i >= 0; i -= 1) {
          nodeStack.add(kids[i]);
          depthStack.add(nextDepth);
        }
      }
    }

    _depthToY
      ..clear()
      ..add(0.0);
    final margin = parentChildMargin;
    for (var d = 0; d < _maxParentHeightByDepth.length; d++) {
      final maxH = _maxParentHeightByDepth[d];
      final nextY = maxH.isFinite ? max(0.0, _depthToY[d] + maxH + margin) : 0.0;
      _depthToY.add(nextY);
    }
  }

  _LinkedYList _separate(TidyNode node, int childIndex, _LinkedYList yListStart) {
    var yList = yListStart;
    final children = node.children;
    TidyNode? leftNode = children[childIndex - 1];
    TidyNode? rightNode = children[childIndex];
    var leftMod = leftNode.tidyData.modifierToSubtree;
    var rightMod = rightNode.tidyData.modifierToSubtree;
    final margin = peerMargin;

    while (leftNode != null && rightNode != null) {
      final leftBottom = leftNode.bottom;
      if (leftBottom > yList.bottom) {
        final next = yList.pop();
        if (next == null) {
          throw StateError(
            'Invalid contour state: left.bottom=$leftBottom, '
            'yList.bottom=${yList.bottom}.',
          );
        }
        yList = next;
      }

      final dist = (leftMod + leftNode.relativeX + leftNode.width * 0.5) -
          (rightMod + rightNode.relativeX - rightNode.width * 0.5) +
          margin;
      if (dist > 0) {
        rightMod += dist;
        _moveSubtree(node, childIndex, yList.index, dist);
      }

      final rightBottom = rightNode.bottom;
      if (leftBottom <= rightBottom) {
        final leftKids = leftNode.children;
        if (leftKids.isNotEmpty) {
          leftNode = leftKids.last;
          leftMod += leftNode.tidyData.modifierToSubtree;
        } else {
          final td = leftNode.tidyData;
          leftMod += td.modifierThreadRight;
          leftNode = td.threadRight;
        }
      }
      if (leftBottom >= rightBottom) {
        final rightKids = rightNode.children;
        if (rightKids.isNotEmpty) {
          rightNode = rightKids.first;
          rightMod += rightNode.tidyData.modifierToSubtree;
        } else {
          final td = rightNode.tidyData;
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

    return yList;
  }

  void _setLeftThread(TidyNode node, int currentIndex, TidyNode target, double modifier) {
    final children = node.children;
    final firstTidy = children[0].tidyData;
    final currentTidy = children[currentIndex].tidyData;
    final diff = modifier - firstTidy.modifierExtremeLeft - firstTidy.modifierToSubtree;

    firstTidy.extremeLeft!.tidyData
      ..threadLeft = target
      ..modifierThreadLeft = diff;
    firstTidy
      ..extremeLeft = currentTidy.extremeLeft
      ..modifierExtremeLeft =
          currentTidy.modifierExtremeLeft + currentTidy.modifierToSubtree - firstTidy.modifierToSubtree;
  }

  void _setRightThread(TidyNode node, int currentIndex, TidyNode target, double modifier) {
    final children = node.children;
    final currentTidy = children[currentIndex].tidyData;
    final diff = modifier - currentTidy.modifierExtremeRight - currentTidy.modifierToSubtree;

    currentTidy.extremeRight!.tidyData
      ..threadRight = target
      ..modifierThreadRight = diff;
    final previousTidy = children[currentIndex - 1].tidyData;
    currentTidy
      ..extremeRight = previousTidy.extremeRight
      ..modifierExtremeRight =
          previousTidy.modifierExtremeRight + previousTidy.modifierToSubtree - currentTidy.modifierToSubtree;
  }

  void _moveSubtree(TidyNode node, int currentIndex, int fromIndex, double distance) {
    final children = node.children;
    final childTidy = children[currentIndex].tidyData;
    childTidy.modifierToSubtree += distance;

    if (fromIndex != currentIndex - 1) {
      final indexDiff = (currentIndex - fromIndex).toDouble();
      final step = distance / indexDiff;
      children[fromIndex + 1].tidyData.shiftAcceleration += step;
      childTidy.shiftAcceleration -= step;
      childTidy.shiftChange -= distance - step;
    }
  }

  void _firstWalk(TidyNode node, int depth, bool layered) {
    if (layered) {
      node.y = _depthToY[depth];
    }
    final children = node.children;
    if (children.isEmpty) {
      node._setExtreme();
      return;
    }

    final nextDepth = depth + 1;
    final firstChild = children[0];
    _firstWalk(firstChild, nextDepth, layered);
    var yList = _LinkedYList(0, firstChild.tidyData.extremeRight!.bottom);
    for (var i = 1; i < children.length; i += 1) {
      final currentChild = children[i];
      _firstWalk(currentChild, nextDepth, layered);
      final maxY = currentChild.tidyData.extremeLeft!.bottom;
      yList = _separate(node, i, yList);
      yList = yList.update(i, maxY);
    }

    node
      .._positionRoot()
      .._setExtreme();
  }

  void _secondWalk(TidyNode node, double modSum) {
    final nextModSum = modSum + node.tidyData.modifierToSubtree;
    node.x = node.relativeX + nextModSum;
    final children = node.children;
    if (children.isNotEmpty) {
      var speed = 0.0;
      var delta = 0.0;
      for (var i = 0; i < children.length; i++) {
        final child = children[i];
        final childTidy = child.tidyData;
        speed += childTidy.shiftAcceleration;
        delta += speed + childTidy.shiftChange;
        childTidy
          ..modifierToSubtree += delta
          ..shiftAcceleration = 0
          ..shiftChange = 0;
        _secondWalk(child, nextModSum);
      }
    }
  }
}

final class _LinkedYList {
  _LinkedYList(this.index, this._y, [this._next]);

  final int index;
  final double _y;
  final _LinkedYList? _next;

  double get bottom => _y;

  _LinkedYList update(int index, double y) {
    var node = this;
    while (node._y <= y) {
      final next = node._next;
      if (next == null) {
        return _LinkedYList(index, y);
      }
      node = next;
    }
    return _LinkedYList(index, y, node);
  }

  _LinkedYList? pop() => _next;
}

extension _TidyNodeAlgorithm on TidyNode {
  void _setExtreme() {
    final data = tidyData;
    if (children.isEmpty) {
      data
        ..extremeLeft = this
        ..extremeRight = this
        ..modifierExtremeLeft = 0
        ..modifierExtremeRight = 0;
      return;
    }

    final first = children.first.tidyData;
    final last = children.last.tidyData;
    data
      ..extremeLeft = first.extremeLeft
      ..modifierExtremeLeft = first.modifierToSubtree + first.modifierExtremeLeft
      ..extremeRight = last.extremeRight
      ..modifierExtremeRight = last.modifierToSubtree + last.modifierExtremeRight;
  }

  void _positionRoot() {
    final first = children.first;
    final firstChildPos = first.relativeX + first.tidyData.modifierToSubtree;
    final last = children.last;
    final lastChildPos = last.relativeX + last.tidyData.modifierToSubtree;
    relativeX = (firstChildPos + lastChildPos) * 0.5;
    tidyData.modifierToSubtree = -relativeX;
  }
}

void _initNode(TidyNode node) {
  final data = node.tidy ?? TidyData();
  data
    ..extremeLeft = null
    ..extremeRight = null
    ..shiftAcceleration = 0
    ..shiftChange = 0
    ..modifierToSubtree = 0
    ..modifierExtremeLeft = 0
    ..modifierExtremeRight = 0
    ..threadLeft = null
    ..threadRight = null
    ..modifierThreadLeft = 0
    ..modifierThreadRight = 0;

  node
    ..tidy = data
    ..x = 0
    ..y = 0
    ..relativeX = 0
    ..relativeY = 0;
}
