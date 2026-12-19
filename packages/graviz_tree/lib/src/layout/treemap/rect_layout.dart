import 'dart:math' as m;
import 'dart:typed_data';
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

typedef TreeMapRuntime<D> =
    TreeLayoutRuntime<D, RectLayoutAttr, NoneLayoutAttr>;

class RectTreeMapLayout<D> extends TreeMapLayout<D, RectLayoutAttr> {
  final RectTreeMapChildLayout<D> layout;
  final Fun2<TreeNode<D>, double> valueFun;

  final Fun2<TreeNode<D>, double>? paddingInner;
  final Fun2<TreeNode<D>, double>? paddingLeft;
  final Fun2<TreeNode<D>, double>? paddingTop;
  final Fun2<TreeNode<D>, double>? paddingRight;
  final Fun2<TreeNode<D>, double>? paddingBottom;
  final Fun3<TreeNode<D>, TreeNode<D>, int>? sortFun;
  final bool round;
  // Both the tile and the layout can be shared. Preserve row orientation across
  // resizes of the same mark without leaking it into other marks.
  final Expando<Expando<_TreeMapRowCache<D>>> _rowsByMark = Expando();

  Expando<_TreeMapRowCache<D>> _rowCache(Object mark) =>
      _rowsByMark[mark] ??= Expando();

  RectTreeMapLayout({
    required this.layout,
    required this.valueFun,
    this.round = true,
    this.paddingBottom,
    this.paddingInner,
    this.paddingLeft,
    this.paddingRight,
    this.paddingTop,
    this.sortFun,
  });

  void _layoutSubtree(
    Context context,
    TreeMapRuntime<D> layout,
    TreeNode<D> startRoot,
    RectLayoutAttr startLR,
    int? maxAbsDepth,
  ) {
    final stack = <TreeNode<D>>[startRoot];
    final attrStack = <RectLayoutAttr>[startLR];
    final doRound = round;
    final hasPadInner = paddingInner != null;
    final hasPadLeft = paddingLeft != null;
    final hasPadTop = paddingTop != null;
    final hasPadRight = paddingRight != null;
    final hasPadBottom = paddingBottom != null;

    while (stack.isNotEmpty) {
      final parent = stack.removeLast();
      final lr = attrStack.removeLast();
      final children = parent.children;
      if (children.isEmpty ||
          (maxAbsDepth != null && parent.depth >= maxAbsDepth)) {
        if (doRound) _roundAttr(lr);
        continue;
      }

      if (lr.value <= 0) {
        _clearChildren(layout, children);
        if (doRound) _roundAttr(lr);
        continue;
      }

      final double pInner = hasPadInner ? getPaddingInner(parent) : 0.0;
      final halfInner = pInner * 0.5;
      var x0 =
          lr.left + (hasPadLeft ? getPaddingLeft(parent) : 0.0) - halfInner;
      var y0 = lr.top + (hasPadTop ? getPaddingTop(parent) : 0.0) - halfInner;
      var x1 =
          lr.right - (hasPadRight ? getPaddingRight(parent) : 0.0) + halfInner;
      var y1 =
          lr.bottom -
          (hasPadBottom ? getPaddingBottom(parent) : 0.0) +
          halfInner;

      if (x1 < x0) x0 = x1 = (x0 + x1) * 0.5;
      if (y1 < y0) y0 = y1 = (y0 + y1) * 0.5;
      final cRect = Rect.fromLTRB(x0, y0, x1, y1);
      this.layout.onLayout(context, layout, parent, cRect);
      if (doRound) _roundAttr(lr);

      final childCount = children.length;
      if (pInner > 0) {
        for (var i = childCount - 1; i >= 0; i--) {
          final child = children[i];
          final childLR = layout[child];
          childLR.left += halfInner;
          childLR.right -= halfInner;
          childLR.top += halfInner;
          childLR.bottom -= halfInner;
          if (childLR.right < childLR.left) {
            childLR.left = childLR.right = (childLR.left + childLR.right) * 0.5;
          }
          if (childLR.bottom < childLR.top) {
            childLR.top = childLR.bottom = (childLR.top + childLR.bottom) * 0.5;
          }
          if (child.children.isEmpty ||
              (maxAbsDepth != null && child.depth >= maxAbsDepth)) {
            if (doRound) _roundAttr(childLR);
          } else {
            stack.add(child);
            attrStack.add(childLR);
          }
        }
      } else {
        for (var i = childCount - 1; i >= 0; i--) {
          final child = children[i];
          final isTerminal =
              child.children.isEmpty ||
              (maxAbsDepth != null && child.depth >= maxAbsDepth);
          if (isTerminal) {
            if (doRound) _roundAttr(layout[child]);
          } else {
            stack.add(child);
            attrStack.add(layout[child]);
          }
        }
      }
    }
  }

  void _initValues(TreeMapRuntime<D> layout, TreeNode<D> root) {
    final nodes = <TreeNode<D>>[root];
    final attrs = <RectLayoutAttr>[layout[root]];
    final parents = <int>[-1];
    for (var i = 0; i < nodes.length; i++) {
      final node = nodes[i];
      attrs[i].value = node.isLeaf ? safeValue(valueFun(node)) : 0;
      for (final child in node.children) {
        nodes.add(child);
        attrs.add(layout[child]);
        parents.add(i);
      }
    }
    for (var i = nodes.length - 1; i > 0; i--) {
      attrs[parents[i]].value += attrs[i].value;
    }
  }

  double getPaddingInner(TreeNode<D> data) {
    final v = paddingInner?.call(data) ?? 0.0;
    return v > 0.0 ? v : 0.0;
  }

  double getPaddingTop(TreeNode<D> data) {
    final v = paddingTop?.call(data) ?? 0.0;
    return v > 0.0 ? v : 0.0;
  }

  double getPaddingLeft(TreeNode<D> data) {
    final v = paddingLeft?.call(data) ?? 0.0;
    return v > 0.0 ? v : 0.0;
  }

  double getPaddingRight(TreeNode<D> data) {
    final v = paddingRight?.call(data) ?? 0.0;
    return v > 0.0 ? v : 0.0;
  }

  double getPaddingBottom(TreeNode<D> data) {
    final v = paddingBottom?.call(data) ?? 0.0;
    return v > 0.0 ? v : 0.0;
  }

  static void _roundAttr(RectLayoutAttr lr) {
    lr.left = lr.left.roundToDouble();
    lr.top = lr.top.roundToDouble();
    lr.right = lr.right.roundToDouble();
    lr.bottom = lr.bottom.roundToDouble();
  }

  @override
  NoneLayoutAttr generateEdgeAttr(TreeNode<D> from, TreeNode<D> to) =>
      NoneLayoutAttr.none;

  @override
  RectLayoutAttr generateNodeAttr(TreeNode<D> node) => RectLayoutAttr();

  int? _resolveMaxAbsDepth(TreeMapRuntime<D> layout, TreeNode<D> fallbackRoot) {
    final mark = layout.mark;
    if (mark is! BaseTreeMark<D>) return null;
    final depth = mark.maxVisibleDepth;
    if (depth == null) return null;
    final root = mark.drillController.currentRoot ?? fallbackRoot;
    return root.depth + depth;
  }

  @override
  void onLayout(CoreMarkView view, TreeMapRuntime<D> layout, _) {
    final width = view.width;
    final height = view.height;

    final root = layout.data.root;
    if (root == null) {
      return;
    }

    _initValues(layout, root);

    final rootLR = layout[root];
    rootLR.left = 0;
    rootLR.top = 0;
    rootLR.right = width;
    rootLR.bottom = height;

    final maxAbsDepth = _resolveMaxAbsDepth(layout, root);
    _layoutSubtree(view.context, layout, root, rootLR, maxAbsDepth);
  }

  @override
  void onLayoutChildren(
    CoreMarkView view,
    TreeLayoutRuntime<D, RectLayoutAttr, NoneLayoutAttr> dr,
    LayoutCallback ref,
    TreeNode<D> layoutNode,
    bool useParentSize,
  ) {
    if (useParentSize) {
      throw ArgumentError.value(
        useParentSize,
        'useParentSize',
        'RectTreeMapLayout does not support parent sizing',
      );
    }
    _initValues(dr, layoutNode);

    final rootLR = dr[layoutNode];
    rootLR.left = 0;
    rootLR.top = 0;
    rootLR.right = view.width;
    rootLR.bottom = view.height;

    final mark = dr.mark;
    final depthLimit = mark is BaseTreeMark<D> ? mark.maxVisibleDepth : null;
    final maxAbsDepth = depthLimit == null
        ? null
        : layoutNode.depth + depthLimit;
    _layoutSubtree(view.context, dr, layoutNode, rootLR, maxAbsDepth);
  }

  @override
  bool get isDynamicLayout => false;

  @override
  bool get supportChildLayout => true;

  @override
  bool get canDrillDown => true;
}

extension _TileOrder<D> on TreeMapRuntime<D> {
  RectTreeMapLayout<D>? get owner {
    final source = mark;
    if (source is! BaseTreeMark<D>) return null;
    final strategy = source.transformLayout;
    return strategy is RectTreeMapLayout<D> ? strategy : null;
  }

  List<TreeNode<D>> orderedChildren(TreeNode<D> node, {bool mutable = false}) {
    final compare = owner?.sortFun;
    if (compare == null && !mutable) return node.children;
    final copy = List<TreeNode<D>>.of(node.children, growable: false);
    if (compare != null) copy.sort(compare);
    return copy;
  }
}

abstract class RectTreeMapChildLayout<D> {
  const RectTreeMapChildLayout();

  void onLayout(
    Context context,
    TreeMapRuntime<D> layout,
    TreeNode<D> node,
    Rect rect,
  );
}

class BinaryLayout<D> extends RectTreeMapChildLayout<D> {
  final Sort? sort;

  const BinaryLayout({this.sort = Sort.desc});

  @override
  void onLayout(
    Context context,
    TreeMapRuntime<D> layout,
    TreeNode<D> node,
    Rect rect,
  ) {
    final children = layout.orderedChildren(node, mutable: sort != null);
    final count = children.length;
    if (count == 0) return;

    if (count == 1) {
      final childLR = layout[children[0]];
      if (safeValue(childLR.value) <= 0) {
        _clearNode(layout, children[0]);
      } else {
        childLR.left = rect.left;
        childLR.top = rect.top;
        childLR.right = rect.right;
        childLR.bottom = rect.bottom;
      }
      return;
    }

    final attrs = List<RectLayoutAttr>.generate(
      count,
      (i) => layout[children[i]],
      growable: false,
    );
    final values = Float64List(count);
    for (var i = 0; i < count; i++) {
      values[i] = safeValue(attrs[i].value);
    }
    if (sort != null && layout.owner?.sortFun == null) {
      _sortParallelByValue(children, attrs, values, sort!);
    }

    final prefixSums = Float64List(count + 1);
    var acc = 0.0;
    for (var i = 0; i < count; i++) {
      acc += values[i];
      prefixSums[i + 1] = acc;
    }
    if (acc <= 0) {
      _clearChildren(layout, children);
      return;
    }

    final pending = [
      (0, count, acc, rect.left, rect.top, rect.right, rect.bottom),
    ];
    while (pending.isNotEmpty) {
      final (start, end, value, left, top, right, bottom) = pending
          .removeLast();
      if (value <= 0) {
        _clearNodes(layout, children, start, end);
        continue;
      }

      if (start >= end - 1) {
        if (start < attrs.length) {
          final nodeData = attrs[start];
          nodeData.left = left;
          nodeData.top = top;
          nodeData.right = right;
          nodeData.bottom = bottom;
        }
        continue;
      }

      final splitIndex = _findSplitIndex(prefixSums, start, end, value);
      final valueOffset = prefixSums[start];
      final leftValue = prefixSums[splitIndex] - valueOffset;
      final rightValue = value - leftValue;
      final width = right - left;
      final height = bottom - top;
      if (width > height) {
        final splitX = left + width * (leftValue / value);
        pending.add((start, splitIndex, leftValue, left, top, splitX, bottom));
        pending.add((splitIndex, end, rightValue, splitX, top, right, bottom));
      } else {
        final splitY = top + height * (leftValue / value);
        pending.add((start, splitIndex, leftValue, left, top, right, splitY));
        pending.add((splitIndex, end, rightValue, left, splitY, right, bottom));
      }
    }
  }

  static int _findSplitIndex(
    Float64List sums,
    int start,
    int end,
    double value,
  ) {
    final valueOffset = sums[start];
    final targetValue = (value * 0.5) + valueOffset;
    var left = start + 1;
    var right = end - 1;

    while (left < right) {
      final mid = (left + right) >>> 1;
      if (sums[mid] < targetValue) {
        left = mid + 1;
      } else {
        right = mid;
      }
    }
    if (left > start + 1) {
      final currentDiff = (sums[left] - targetValue).abs();
      final previousDiff = (targetValue - sums[left - 1]).abs();
      if (previousDiff < currentDiff) {
        return left - 1;
      }
    }

    return left;
  }
}

class DiceLayout<D> extends RectTreeMapChildLayout<D> {
  const DiceLayout();

  static void layoutChildren<D>(
    TreeMapRuntime<D> layout,
    Rect area,
    List<TreeNode<D>> nodeList,
  ) {
    if (nodeList.isEmpty) {
      return;
    }
    final allRatio = _computeAllRatio(layout, nodeList);
    layoutRange(layout, area, nodeList, 0, nodeList.length, allRatio);
  }

  static void layoutRange<D>(
    TreeMapRuntime<D> layout,
    Rect area,
    List<TreeNode<D>> nodeList,
    int start,
    int end,
    double allRatio,
  ) {
    if (start >= end) {
      return;
    }
    if (!allRatio.isFinite || allRatio <= 0) {
      _clearNodes(layout, nodeList, start, end);
      return;
    }
    var leftOffset = area.left;
    final scale = area.width / allRatio;
    final top = area.top;
    final bottom = area.bottom;
    for (var i = start; i < end; i++) {
      final nodeLR = layout[nodeList[i]];
      final w2 = safeValue(nodeLR.value) * scale;
      nodeLR.left = leftOffset;
      nodeLR.top = top;
      nodeLR.right = leftOffset + w2;
      nodeLR.bottom = bottom;
      leftOffset += w2;
    }
  }

  static void _layoutRangeAttrs<D>(
    TreeMapRuntime<D> layout,
    List<TreeNode<D>> nodeList,
    List<RectLayoutAttr> attrs,
    Float64List values,
    int start,
    int end,
    double allRatio,
    double left,
    double top,
    double width,
    double height,
  ) {
    if (start >= end) return;
    if (!allRatio.isFinite || allRatio <= 0) {
      _clearNodes(layout, nodeList, start, end);
      return;
    }
    var leftOffset = left;
    final scale = width / allRatio;
    final bottom = top + height;
    for (var i = start; i < end; i++) {
      final nodeLR = attrs[i];
      final w2 = values[i] * scale;
      nodeLR.left = leftOffset;
      nodeLR.top = top;
      nodeLR.right = leftOffset + w2;
      nodeLR.bottom = bottom;
      leftOffset += w2;
    }
  }

  @override
  void onLayout(
    Context context,
    TreeMapRuntime<D> layout,
    TreeNode<D> node,
    Rect rect,
  ) {
    if (node.isNotChildren) {
      return;
    }
    layoutChildren(layout, rect, layout.orderedChildren(node));
  }
}

class SliceLayout<D> extends RectTreeMapChildLayout<D> {
  const SliceLayout();

  static void layoutChildren<D>(
    TreeMapRuntime<D> layout,
    Rect rect,
    List<TreeNode<D>> nodeList,
  ) {
    final allValue = _computeAllRatio(layout, nodeList);
    layoutRange(layout, rect, nodeList, 0, nodeList.length, allValue);
  }

  static void layoutRange<D>(
    TreeMapRuntime<D> layout,
    Rect rect,
    List<TreeNode<D>> nodeList,
    int start,
    int end,
    double allValue,
  ) {
    if (start >= end) {
      return;
    }
    if (!allValue.isFinite || allValue <= 0) {
      _clearNodes(layout, nodeList, start, end);
      return;
    }
    final left = rect.left;
    final right = rect.right;
    final scale = rect.height / allValue;
    var topOffset = rect.top;
    for (var i = start; i < end; i++) {
      final nodeLR = layout[nodeList[i]];
      final h2 = safeValue(nodeLR.value) * scale;
      nodeLR.left = left;
      nodeLR.top = topOffset;
      nodeLR.right = right;
      nodeLR.bottom = topOffset + h2;
      topOffset += h2;
    }
  }

  static void _layoutRangeAttrs<D>(
    TreeMapRuntime<D> layout,
    List<TreeNode<D>> nodeList,
    List<RectLayoutAttr> attrs,
    Float64List values,
    int start,
    int end,
    double allValue,
    double left,
    double top,
    double width,
    double height,
  ) {
    if (start >= end) return;
    if (!allValue.isFinite || allValue <= 0) {
      _clearNodes(layout, nodeList, start, end);
      return;
    }
    final right = left + width;
    final scale = height / allValue;
    var topOffset = top;
    for (var i = start; i < end; i++) {
      final nodeLR = attrs[i];
      final h2 = values[i] * scale;
      nodeLR.left = left;
      nodeLR.top = topOffset;
      nodeLR.right = right;
      nodeLR.bottom = topOffset + h2;
      topOffset += h2;
    }
  }

  @override
  void onLayout(
    Context context,
    TreeMapRuntime<D> layout,
    TreeNode<D> node,
    Rect rect,
  ) {
    layoutChildren(layout, rect, layout.orderedChildren(node));
  }
}

class SliceDiceLayout<D> extends RectTreeMapChildLayout<D> {
  const SliceDiceLayout();

  @override
  void onLayout(
    Context context,
    TreeMapRuntime<D> layout,
    TreeNode<D> node,
    Rect rect,
  ) {
    if (node.depth.isOdd) {
      SliceLayout.layoutChildren(layout, rect, layout.orderedChildren(node));
    } else {
      DiceLayout.layoutChildren(layout, rect, layout.orderedChildren(node));
    }
  }
}

class SquareLayout<D> extends RectTreeMapChildLayout<D> {
  static const double phi = 1.618033988749895;
  static const double _epsilon = 1e-9;

  final double ratio;
  final Sort? sort;

  const SquareLayout({this.ratio = phi, this.sort = Sort.desc});

  @override
  void onLayout(
    Context context,
    TreeMapRuntime<D> layout,
    TreeNode<D> node,
    Rect rect,
  ) {
    final nodes = layout.orderedChildren(node, mutable: sort != null);
    final count = nodes.length;
    if (count == 0) return;

    final totalValue = safeValue(layout[node].value);
    if (totalValue <= 0) {
      _clearChildren(layout, nodes);
      return;
    }

    if (count == 1) {
      final childLR = layout[nodes[0]];
      if (safeValue(childLR.value) <= 0) {
        _clearNode(layout, nodes[0]);
      } else {
        childLR.left = rect.left;
        childLR.top = rect.top;
        childLR.right = rect.right;
        childLR.bottom = rect.bottom;
      }
      return;
    }

    // 一次提取 attrs 与 values 并行排序，避免 HashMap 与重复 layout[child] 查找
    final attrs = List<RectLayoutAttr>.generate(
      count,
      (i) => layout[nodes[i]],
      growable: false,
    );
    final values = Float64List(count);
    for (var i = 0; i < count; i++) {
      values[i] = safeValue(attrs[i].value);
    }
    if (sort != null && layout.owner?.sortFun == null) {
      _sortParallelByValue(nodes, attrs, values, sort!);
    }

    _rows(values, rect, ratio, totalValue, (start, end, sum, dice, bounds) {
      final draw = dice
          ? DiceLayout._layoutRangeAttrs<D>
          : SliceLayout._layoutRangeAttrs<D>;
      draw(
        layout,
        nodes,
        attrs,
        values,
        start,
        end,
        sum,
        bounds.left,
        bounds.top,
        bounds.width,
        bounds.height,
      );
    });
  }

  static List<TreeMapRowNode<D>> calculateRows<D>(
    TreeMapRuntime<D> layout,
    List<TreeNode<D>> nodes,
    Rect rect,
    double targetRatio,
    double totalValue,
  ) {
    final resultRows = <TreeMapRowNode<D>>[];
    final count = nodes.length;
    if (count == 0 || totalValue <= 0) return resultRows;

    final values = Float64List(count);
    for (var i = 0; i < count; i++) {
      values[i] = safeValue(layout[nodes[i]].value);
    }

    _rows(values, rect, targetRatio, totalValue, (
      start,
      end,
      sum,
      dice,
      bounds,
    ) {
      resultRows.add(
        TreeMapRowNode(nodes, sum, dice, bounds, start: start, endIndex: end),
      );
    });
    return resultRows;
  }

  static void _rows(
    Float64List values,
    Rect rect,
    double targetRatio,
    double totalValue,
    void Function(int, int, double, bool, Rect) emit,
  ) {
    final count = values.length;
    final safeTargetRatio = targetRatio.isFinite && targetRatio > 1.0
        ? targetRatio
        : 1.0;
    var x = rect.left;
    var y = rect.top;
    var width = rect.width;
    var height = rect.height;
    var remainingValue = totalValue;

    var startIndex = 0;

    while (startIndex < count) {
      final sideLength = width < height ? width : height;
      final isVerticalLayout = width < height;
      final dice = isVerticalLayout;

      if (sideLength < _epsilon || remainingValue <= 0) {
        var sum = 0.0;
        for (var i = startIndex; i < count; i++) {
          sum += values[i];
        }
        emit(startIndex, count, sum, dice, Rect.fromLTWH(x, y, width, height));
        break;
      }

      var firstIndex = startIndex;
      var rowSum = values[firstIndex];
      while (rowSum == 0 && firstIndex + 1 < count) {
        firstIndex++;
        rowSum += values[firstIndex];
      }
      var rowMax = rowSum;
      var rowMin = rowSum;

      final aspect = width == 0 || height == 0
          ? double.infinity
          : m.max(height / width, width / height);
      final alpha = aspect / (remainingValue * safeTargetRatio);
      var currentWorstRatio = _calculateWorstRatio(
        rowSum,
        rowMax,
        rowMin,
        alpha,
      );

      var endIndex = firstIndex + 1;
      while (endIndex < count) {
        final nextValue = values[endIndex];
        final nextSum = rowSum + nextValue;
        final nextMax = nextValue > rowMax ? nextValue : rowMax;
        final nextMin = nextValue < rowMin ? nextValue : rowMin;

        final nextWorstRatio = _calculateWorstRatio(
          nextSum,
          nextMax,
          nextMin,
          alpha,
        );

        // 如果添加下一个节点能改善或保持长宽比，则添加
        if (nextWorstRatio <= currentWorstRatio + _epsilon) {
          rowSum = nextSum;
          rowMax = nextMax;
          rowMin = nextMin;
          currentWorstRatio = nextWorstRatio;
          endIndex++;
        } else {
          break;
        }
      }

      // 创建当前行
      var rowShare = rowSum / remainingValue;
      if (rowShare < 0.0) rowShare = 0.0;
      if (rowShare > 1.0) rowShare = 1.0;

      final rowRect = _createRowRect(
        x,
        y,
        width,
        height,
        rowShare,
        isVerticalLayout,
      );

      emit(startIndex, endIndex, rowSum, dice, rowRect);

      // 更新剩余区域
      if (isVerticalLayout) {
        final usedHeight = rowRect.height;
        y += usedHeight;
        height -= usedHeight;
      } else {
        final usedWidth = rowRect.width;
        x += usedWidth;
        width -= usedWidth;
      }

      remainingValue -= rowSum;
      if (remainingValue <= 0) remainingValue = 0;
      startIndex = endIndex;
    }
  }

  static double _calculateWorstRatio(
    double sum,
    double maxVal,
    double minVal,
    double alpha,
  ) {
    if (sum <= 0) return double.infinity;

    final beta = sum * sum * alpha;
    if (beta <= 0 || !beta.isFinite || minVal <= 0) return double.infinity;
    final maxRatio = maxVal / beta;
    final minRatio = beta / minVal;
    return maxRatio > minRatio ? maxRatio : minRatio;
  }

  /// 创建行的矩形区域
  static Rect _createRowRect(
    double x,
    double y,
    double width,
    double height,
    double share,
    bool isVerticalLayout,
  ) {
    if (isVerticalLayout) {
      return Rect.fromLTWH(x, y, width, height * share);
    } else {
      return Rect.fromLTWH(x, y, width * share, height);
    }
  }
}

class ResquareLayout<D> extends RectTreeMapChildLayout<D> {
  final double rowsRatio;

  const ResquareLayout({this.rowsRatio = SquareLayout.phi});

  @override
  void onLayout(
    Context context,
    TreeMapRuntime<D> layout,
    TreeNode<D> node,
    Rect rect,
  ) {
    final children = node.children;
    final totalValue = safeValue(layout[node].value);
    if (totalValue <= 0) {
      _clearChildren(layout, children);
      return;
    }

    final owner = layout.owner;
    final cache = owner?._rowCache(layout.mark);
    final order = layout.orderedChildren(node);
    var cachedRows = cache?[node];
    final isCacheValid =
        cachedRows != null && _validateCache(cachedRows, order, rowsRatio);

    if (!isCacheValid) {
      final sorted = List<TreeNode<D>>.of(order, growable: false);
      if (owner?.sortFun == null) {
        _sortChildrenByValue(layout, sorted, Sort.desc);
      }
      final rows = SquareLayout.calculateRows(
        layout,
        sorted,
        rect,
        rowsRatio,
        totalValue,
      );
      cachedRows = _TreeMapRowCache(List.of(order), sorted, rows, rowsRatio);
      if (cache != null) cache[node] = cachedRows;
    }
    _layoutRows(
      layout,
      cachedRows,
      rect,
      totalValue,
      updateValues: isCacheValid,
    );
  }

  bool _validateCache(
    _TreeMapRowCache<D> cache,
    List<TreeNode<D>> currentChildren,
    double ratio,
  ) {
    final children = cache.original;
    if (cache.ratio != ratio || children.length != currentChildren.length) {
      return false;
    }
    for (var i = 0; i < children.length; i++) {
      final oldChild = children[i];
      final currentChild = currentChildren[i];
      if (!identical(oldChild, currentChild)) {
        return false;
      }
    }
    return true;
  }

  void _layoutRows(
    TreeMapRuntime<D> layout,
    _TreeMapRowCache<D> cache,
    Rect rect,
    double totalValue, {
    required bool updateValues,
  }) {
    final rows = cache.rows;
    final safeTotalValue = safeValue(totalValue);
    if (safeTotalValue <= 0) {
      for (final row in rows) {
        _clearNodes(layout, row.children, row.start, row.end);
      }
      return;
    }

    final nodes = cache.children;
    if (updateValues) {
      for (var r = 0; r < rows.length; r++) {
        final row = rows[r];
        var sum = 0.0;
        for (var i = row.start; i < row.end; i++) {
          sum += safeValue(layout[nodes[i]].value);
        }
        row.value = sum;
      }
    }

    var x = rect.left;
    var y = rect.top;
    final right = rect.right;
    final bottom = rect.bottom;
    var remainingValue = safeTotalValue;
    for (var r = 0; r < rows.length; r++) {
      final row = rows[r];
      final value = safeValue(row.value);
      var rowShare = remainingValue > 0 ? value / remainingValue : 0.0;
      if (rowShare < 0.0) rowShare = 0.0;
      if (rowShare > 1.0) rowShare = 1.0;
      if (row.dice) {
        final nextY = y + (bottom - y) * rowShare;
        final rowRect = Rect.fromLTRB(x, y, right, nextY);
        row.rect = rowRect;
        DiceLayout.layoutRange(
          layout,
          rowRect,
          nodes,
          row.start,
          row.end,
          value,
        );
        y = nextY;
      } else {
        final nextX = x + (right - x) * rowShare;
        final rowRect = Rect.fromLTRB(x, y, nextX, bottom);
        row.rect = rowRect;
        SliceLayout.layoutRange(
          layout,
          rowRect,
          nodes,
          row.start,
          row.end,
          value,
        );
        x = nextX;
      }
      remainingValue -= value;
    }
  }
}

class TreeMapRowNode<D> {
  final bool dice;
  final List<TreeNode<D>> children;
  final int start;
  final int end;
  double value;
  Rect rect;

  TreeMapRowNode(
    this.children,
    this.value,
    this.dice,
    this.rect, {
    this.start = 0,
    int? endIndex,
  }) : end = endIndex ?? children.length;
}

class _TreeMapRowCache<D> {
  final List<TreeNode<D>> original;
  final List<TreeNode<D>> children;
  final List<TreeMapRowNode<D>> rows;
  final double ratio;

  _TreeMapRowCache(this.original, this.children, this.rows, this.ratio);
}

void _sortParallelByValue<D>(
  List<TreeNode<D>> children,
  List<RectLayoutAttr> attrs,
  Float64List values,
  Sort sort,
) {
  final count = children.length;
  if (count < 2) return;
  final asc = sort == Sort.asc;
  if (count <= 16) {
    // 稳定插入排序，无 HashMap/临时数组分配
    for (var i = 1; i < count; i++) {
      final keyNode = children[i];
      final keyAttr = attrs[i];
      final keyVal = values[i];
      var j = i - 1;
      while (j >= 0 && (asc ? values[j] > keyVal : values[j] < keyVal)) {
        children[j + 1] = children[j];
        attrs[j + 1] = attrs[j];
        values[j + 1] = values[j];
        j--;
      }
      children[j + 1] = keyNode;
      attrs[j + 1] = keyAttr;
      values[j + 1] = keyVal;
    }
    return;
  }

  final indices = List<int>.generate(count, (i) => i, growable: false);
  if (asc) {
    indices.sort((a, b) => values[a].compareTo(values[b]));
  } else {
    indices.sort((a, b) => values[b].compareTo(values[a]));
  }
  final origNodes = List<TreeNode<D>>.of(children, growable: false);
  final origAttrs = List<RectLayoutAttr>.of(attrs, growable: false);
  final origValues = Float64List.fromList(values);
  for (var i = 0; i < count; i++) {
    final idx = indices[i];
    children[i] = origNodes[idx];
    attrs[i] = origAttrs[idx];
    values[i] = origValues[idx];
  }
}

void _sortChildrenByValue<D>(
  TreeMapRuntime<D> layout,
  List<TreeNode<D>> children,
  Sort sort,
) {
  final count = children.length;
  if (count < 2) {
    return;
  }
  final values = Float64List(count);
  for (var i = 0; i < count; i++) {
    values[i] = safeValue(layout[children[i]].value);
  }
  final asc = sort == Sort.asc;
  if (count <= 16) {
    for (var i = 1; i < count; i++) {
      final keyNode = children[i];
      final keyVal = values[i];
      var j = i - 1;
      while (j >= 0 && (asc ? values[j] > keyVal : values[j] < keyVal)) {
        children[j + 1] = children[j];
        values[j + 1] = values[j];
        j--;
      }
      children[j + 1] = keyNode;
      values[j + 1] = keyVal;
    }
    return;
  }
  final indices = List<int>.generate(count, (i) => i, growable: false);
  if (asc) {
    indices.sort((a, b) => values[a].compareTo(values[b]));
  } else {
    indices.sort((a, b) => values[b].compareTo(values[a]));
  }
  final origNodes = List<TreeNode<D>>.of(children, growable: false);
  for (var i = 0; i < count; i++) {
    children[i] = origNodes[indices[i]];
  }
}

double _computeAllRatio<D>(TreeMapRuntime<D> layout, List<TreeNode<D>> list) {
  var area = 0.0;
  for (var i = 0; i < list.length; i++) {
    area += safeValue(layout[list[i]].value);
  }
  return area;
}

void _clearChildren<D>(TreeMapRuntime<D> layout, List<TreeNode<D>> children) {
  for (var i = 0; i < children.length; i++) {
    _clearNode(layout, children[i]);
  }
}

void _clearNodes<D>(
  TreeMapRuntime<D> layout,
  List<TreeNode<D>> nodes,
  int start,
  int end,
) {
  final safeEnd = end.clamp(0, nodes.length);
  for (var i = start.clamp(0, nodes.length); i < safeEnd; i++) {
    _clearNode(layout, nodes[i]);
  }
}

void _clearNode<D>(TreeMapRuntime<D> layout, TreeNode<D> node) {
  final stack = <TreeNode<D>>[node];
  while (stack.isNotEmpty) {
    final cur = stack.removeLast();
    final lr = layout[cur];
    lr.left = 0;
    lr.top = 0;
    lr.right = 0;
    lr.bottom = 0;
    final children = cur.children;
    if (children.isNotEmpty) {
      stack.addAll(children);
    }
  }
}
