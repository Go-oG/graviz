import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import 'core/inner_tidy_layout.dart' as tidy;
import 'core/layout.dart' as tidy;
import 'core/node.dart' as tidy;

Size _defaultNodeSizeFun<D>(TreeNode<D> node) => const Size(24, 24);

class TidyLayout<D> extends RectTreeLayout<D> {
  final TidyLayoutType layoutType;
  final Fun2<TreeNode<D>, Size> nodeSizeFun;
  final TreeFitMode fitMode;
  final Direction direction;
  final double parentChildMargin;
  final double peerMargin;
  final double padding;

  TidyLayout({
    this.layoutType = TidyLayoutType.layeredTidy,
    this.fitMode = TreeFitMode.contain,
    this.direction = Direction.ttb,
    this.parentChildMargin = 160,
    this.peerMargin = 16,
    this.padding = 8,
    Fun2<TreeNode<D>, Size>? nodeSizeFun,
    super.center,
    super.rootInCenter,
    super.lineStyle,
  }) : nodeSizeFun = nodeSizeFun ?? _defaultNodeSizeFun;

  @override
  bool get canDrillDown => false;

  @override
  bool get isDynamicLayout => false;

  @override
  bool get supportChildLayout => false;

  @override
  bool get supportExpandCollapse => true;

  @override
  void onLayout(CoreMarkView view, dr, LayoutCallback callback) {
    final tree = dr.data;
    final root = tree.root;
    if (root == null) {
      return;
    }

    final vertical = _isVertical;
    final tidyNodes = <tidy.TidyNode>[];
    final attrs = <Rect2LayoutAttr>[];
    final exp = dr.expansionController;
    final checkExpand = exp != null && !exp.isAllExpanded;
    var nextId = 0;

    tidy.TidyNode makeNode(TreeNode<D> node) {
      final rawSize = nodeSizeFun(node);
      final pw = rawSize.width.isFinite && rawSize.width > 0 ? rawSize.width : 24.0;
      final ph = rawSize.height.isFinite && rawSize.height > 0 ? rawSize.height : 24.0;
      final tNode = vertical ? tidy.TidyNode(nextId++, pw, ph) : tidy.TidyNode(nextId++, ph, pw);
      tidyNodes.add(tNode);
      attrs.add(dr[node]);
      return tNode;
    }

    final tidyRoot = makeNode(root);
    final treeStack = <TreeNode<D>>[root];
    final tidyStack = <tidy.TidyNode>[tidyRoot];

    while (treeStack.isNotEmpty) {
      final cur = treeStack.removeLast();
      final curTidy = tidyStack.removeLast();
      final rawChildren = cur.children;
      if (rawChildren.isEmpty || (checkExpand && !exp.isExpanded(cur))) continue;
      final childCount = rawChildren.length;
      final curTidyChildren = curTidy.children;
      for (var i = 0; i < childCount; i++) {
        final childTidy = makeNode(rawChildren[i])..parent = curTidy;
        curTidyChildren.add(childTidy);
      }
      for (var i = childCount - 1; i >= 0; i--) {
        treeStack.add(rawChildren[i]);
        tidyStack.add(curTidyChildren[i]);
      }
    }

    _createCoreLayout().layout(tidyRoot);
    _applyCoreResult(view, tidyNodes, attrs);
    syncLineEdges(dr);
  }

  tidy.Layout _createCoreLayout() {
    switch (layoutType) {
      case TidyLayoutType.basic:
        return tidy.BasicLayout(parentChildMargin: parentChildMargin, peerMargin: peerMargin);
      case TidyLayoutType.tidy:
        return tidy.InnerTidyLayout(parentChildMargin: parentChildMargin, peerMargin: peerMargin);
      case TidyLayoutType.layeredTidy:
        return tidy.InnerTidyLayout.layered(parentChildMargin: parentChildMargin, peerMargin: peerMargin);
    }
  }

  void _applyCoreResult(
    CoreMarkView view,
    List<tidy.TidyNode> tidyNodes,
    List<Rect2LayoutAttr> attrs,
  ) {
    var left = double.infinity;
    var right = double.negativeInfinity;
    var top = double.infinity;
    var bottom = double.negativeInfinity;

    for (var i = 0; i < tidyNodes.length; i++) {
      final tidyNode = tidyNodes[i];
      final hw = tidyNode.width * 0.5;
      final l = tidyNode.x - hw;
      final r = tidyNode.x + hw;
      final t = tidyNode.y;
      final b = t + tidyNode.height;
      if (l < left) left = l;
      if (r > right) right = r;
      if (t < top) top = t;
      if (b > bottom) bottom = b;
    }

    if (!left.isFinite || !right.isFinite || !top.isFinite || !bottom.isFinite) {
      return;
    }

    final pad = padding < 0 ? 0.0 : padding;
    final rawWidth = _isVertical ? view.width : view.height;
    final rawHeight = _isVertical ? view.height : view.width;
    final spanWidth = math.max(1e-9, right - left);
    final spanHeight = math.max(1e-9, bottom - top);
    final availableWidth = math.max(0.0, rawWidth - 2 * pad);
    final availableHeight = math.max(0.0, rawHeight - 2 * pad);

    var scaleX = 1.0;
    var scaleY = 1.0;
    switch (fitMode) {
      case TreeFitMode.stretch:
        scaleX = availableWidth / spanWidth;
        scaleY = availableHeight / spanHeight;
        break;
      case TreeFitMode.contain:
        final scale = math.min(availableWidth / spanWidth, availableHeight / spanHeight);
        scaleX = scale;
        scaleY = scale;
        break;
      case TreeFitMode.none:
        break;
    }

    final usedWidth = spanWidth * scaleX;
    final usedHeight = spanHeight * scaleY;
    final offsetX = pad + (availableWidth - usedWidth) * 0.5;
    final offsetY = pad + (availableHeight - usedHeight) * 0.5;

    switch (direction) {
      case Direction.ttb:
      case Direction.v:
        for (var i = 0; i < tidyNodes.length; i++) {
          final tidyNode = tidyNodes[i];
          final attr = attrs[i];
          final w = tidyNode.width * scaleX;
          final h = tidyNode.height * scaleY;
          attr.x = offsetX + (tidyNode.x - left) * scaleX;
          attr.y = offsetY + (tidyNode.y - top) * scaleY + h * 0.5;
          attr.width = w;
          attr.height = h;
        }
        return;
      case Direction.btt:
        for (var i = 0; i < tidyNodes.length; i++) {
          final tidyNode = tidyNodes[i];
          final attr = attrs[i];
          final w = tidyNode.width * scaleX;
          final h = tidyNode.height * scaleY;
          final y = offsetY + (tidyNode.y - top) * scaleY;
          attr.x = offsetX + (tidyNode.x - left) * scaleX;
          attr.y = rawHeight - y - h * 0.5;
          attr.width = w;
          attr.height = h;
        }
        return;
      case Direction.ltr:
      case Direction.h:
        for (var i = 0; i < tidyNodes.length; i++) {
          final tidyNode = tidyNodes[i];
          final attr = attrs[i];
          final w = tidyNode.width * scaleX;
          final h = tidyNode.height * scaleY;
          attr.x = offsetY + (tidyNode.y - top) * scaleY + h * 0.5;
          attr.y = offsetX + (tidyNode.x - left) * scaleX;
          attr.width = h;
          attr.height = w;
        }
        return;
      case Direction.rtl:
        for (var i = 0; i < tidyNodes.length; i++) {
          final tidyNode = tidyNodes[i];
          final attr = attrs[i];
          final w = tidyNode.width * scaleX;
          final h = tidyNode.height * scaleY;
          final y = offsetY + (tidyNode.y - top) * scaleY;
          attr.x = rawHeight - y - h * 0.5;
          attr.y = offsetX + (tidyNode.x - left) * scaleX;
          attr.width = h;
          attr.height = w;
        }
        return;
    }
  }

  bool get _isVertical => direction == Direction.ttb || direction == Direction.btt || direction == Direction.v;
}
