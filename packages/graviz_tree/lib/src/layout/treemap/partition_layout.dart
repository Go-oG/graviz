import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:graviz/graviz.dart';

import '../../runtime.dart';
import '../../treemap/treemap_mark.dart';

mixin PartitionAttrMixin on LayoutAttr {
  double get value;

  set value(double value);

  void clearPartition();

  void setCartesianPartition({
    required double left,
    required double width,
    required double top,
    required double height,
  });

  void setPolarPartition({
    required double innerRadius,
    required double outerRadius,
    required double maxRadius,
    required Angle startAngle,
    required Angle sweepAngle,
    required Angle padAngle,
    required double cornerRadius,
    required Offset center,
  });
}

abstract class PartitionLayoutBase<D, A extends LayoutAttr> extends TreeMapLayout<D, A> {
  final Fun2<TreeNode<D>, double> valueFun;
  final bool coordUsePolar;
  final Align align;
  final ValueConflictStrategy valueConflictStrategy;
  final double selfWeight;
  final double epsilon;

  final bool isFlame;
  final double? itemHeight;
  final double minRectWidth;
  final double verticalPadding;
  final Comparator<TreeNode<D>>? sort;

  final List<Num> center;
  final List<Num> radius;
  final Angle startAngle;
  final Angle sweepAngle;
  final Angle angleGap;
  final double corner;
  final Fun4<int, int, bool, double>? radiusFun;

  PartitionLayoutBase({
    required this.valueFun,
    required this.coordUsePolar,
    this.align = Align.start,
    this.valueConflictStrategy = ValueConflictStrategy.sum,
    this.selfWeight = 0.0,
    this.epsilon = 1e-9,
    this.isFlame = true,
    this.itemHeight,
    this.minRectWidth = 1.0,
    this.verticalPadding = 0.0,
    this.sort,
    this.center = const [Num.percent(0.5), Num.percent(0.5)],
    this.radius = const [Num.percent(0.15), Num.percent(0.9)],
    this.startAngle = const Angle.radians(-math.pi * 0.5),
    this.sweepAngle = Angle.full,
    this.angleGap = const Angle.radians(0.005),
    this.corner = 0,
    this.radiusFun,
  });

  @override
  void onLayout(CoreMarkView view, TreeLayoutRuntime<D, A, NoneLayoutAttr> dr, _) {
    final tree = dr.data;
    final root = tree.root;
    if (tree.isEmpty || root == null) return;

    final width = view.width;
    final height = view.height;
    if (!width.isFinite || !height.isFinite || width <= 0 || height <= 0) {
      return;
    }
    _initData(tree, dr);

    final rootAttr = _partitionAttr(dr[root]);
    if (!_validValue(rootAttr.value)) {
      _cleanupSubtree(root, dr);
      return;
    }

    if (coordUsePolar) {
      _layoutPolar(view, dr, root, baseDepth: 0, isRoot: true);
    } else {
      _layoutCartesian(root, rootAttr, dr, width, height, rootDepth: 0);
    }
  }

  @override
  void onLayoutChildren(
    CoreMarkView view,
    TreeLayoutRuntime<D, A, NoneLayoutAttr> dr,
    LayoutCallback ref,
    TreeNode<D> layoutNode,
    bool useParentSize,
  ) {
    final tree = dr.data;
    final root = tree.root;
    if (tree.isEmpty || root == null) return;

    final width = view.width;
    final height = view.height;
    if (!width.isFinite || !height.isFinite || width <= 0 || height <= 0) {
      return;
    }

    _initData(tree, dr);
    final rawAttr = dr[layoutNode];
    final attr = _partitionAttr(rawAttr);
    if (!_validValue(attr.value)) {
      _cleanupSubtree(layoutNode, dr);
      return;
    }

    if (coordUsePolar) {
      _layoutPolar(view, dr, layoutNode, baseDepth: layoutNode.depth, isRoot: false);
    } else {
      var rootLeft = 0.0;
      var rootWidth = width;
      if (useParentSize) {
        if (rawAttr is Rect2LayoutAttr) {
          rootLeft = rawAttr.left;
          rootWidth = rawAttr.width;
        } else if (rawAttr is PartitionAttr) {
          rootLeft = rawAttr.left;
          rootWidth = rawAttr.width;
        }
      }
      _layoutCartesian(layoutNode, attr, dr, width, height, rootDepth: 0, rootLeft: rootLeft, rootWidth: rootWidth);
    }
  }

  void _initData(Tree<D> tree, TreeLayoutRuntime<D, A, NoneLayoutAttr> dr) {
    tree.sum(
      (node) => _safeValue(valueFun(node)),
      (node, value) => _partitionAttr(dr[node]).value = value,
      strategy: valueConflictStrategy,
      selfWeight: selfWeight,
    );
  }

  void _layoutCartesian(
    TreeNode<D> root,
    PartitionAttrMixin rootAttr,
    TreeLayoutRuntime<D, A, NoneLayoutAttr> dr,
    double viewWidth,
    double viewHeight, {
    required int rootDepth,
    double rootLeft = 0.0,
    double? rootWidth,
  }) {
    if (viewWidth <= minRectWidth || viewHeight <= minRectWidth) return;
    final maxDepth = rootDepth + root.height;
    final stepY = itemHeight ?? (viewHeight / math.max(1, maxDepth + 1));
    if (!stepY.isFinite || stepY <= 0) return;

    final rectHeight = math.max(0.0, stepY - verticalPadding);
    final width = rootWidth ?? viewWidth;
    final stack = <_PartitionFrame<D>>[_PartitionFrame(root, rootAttr, rootLeft, width, rootDepth)];
    while (stack.isNotEmpty) {
      final frame = stack.removeLast();
      final node = frame.node;
      final attr = frame.attr;
      if (!frame.extent.isFinite || frame.extent <= 0 || frame.extent < minRectWidth || !_validValue(attr.value)) {
        _cleanupSubtree(node, dr);
        continue;
      }

      final top = isFlame ? (viewHeight - (frame.depth + 1) * stepY) : frame.depth * stepY;
      attr.setCartesianPartition(
        left: frame.start,
        width: frame.extent,
        top: top,
        height: rectHeight,
      );

      if (node.children.isEmpty) continue;
      final childFrames = _partitionChildren(
        node: node,
        parentValue: attr.value,
        dr: dr,
        start: frame.start,
        extent: frame.extent,
        minExtent: minRectWidth,
        gap: 0.0,
        nextDepth: frame.depth + 1,
      );
      for (var i = childFrames.length - 1; i >= 0; i--) {
        stack.add(childFrames[i]);
      }
    }
  }

  void _layoutPolar(
    CoreMarkView view,
    TreeLayoutRuntime<D, A, NoneLayoutAttr> dr,
    TreeNode<D> root, {
    required int baseDepth,
    required bool isRoot,
  }) {
    final meta = _buildPolarMeta(view.width, view.height, baseDepth, baseDepth + root.height, isRoot);
    _initPolarRoot(meta, dr, root);
    final radiusList = meta.radiusList;
    final maxRadius = radiusList.last;
    final center = meta.center;
    final cornerRad = corner.abs();
    final gapRad = angleGap.abs.radians;

    final stack = <TreeNode<D>>[root];
    while (stack.isNotEmpty) {
      final node = stack.removeLast();
      final children = node.children;
      if (children.isEmpty) continue;

      final depthIndex = node.depth - baseDepth;
      if (depthIndex < 0 || depthIndex + 2 >= radiusList.length) {
        continue;
      }

      final rawParent = dr[node];
      final parentAttr = _partitionAttr(rawParent);
      if (!_validValue(parentAttr.value)) {
        _cleanupChildren(node, dr);
        continue;
      }

      final Angle? parentStart;
      final Angle? parentSweep;
      if (rawParent is ArcLayoutAttr) {
        parentStart = rawParent.startAngle;
        parentSweep = rawParent.sweepAngle;
      } else if (rawParent is PartitionAttr) {
        parentStart = rawParent.startAngle;
        parentSweep = rawParent.sweepAngle;
      } else {
        continue;
      }

      final childFrames = _partitionChildren(
        node: node,
        parentValue: parentAttr.value,
        dr: dr,
        start: parentStart.radians,
        extent: parentSweep.radians,
        minExtent: 0.0,
        gap: gapRad,
        nextDepth: depthIndex + 1,
      );
      if (childFrames.isEmpty) continue;

      final innerRadius = radiusList[depthIndex + 1];
      final outerRadius = radiusList[depthIndex + 2];
      final gap = _safeAngleGap(parentSweep.abs, childFrames.length);
      for (var i = 0; i < childFrames.length; i++) {
        final frame = childFrames[i];
        frame.attr.setPolarPartition(
          innerRadius: innerRadius,
          outerRadius: outerRadius,
          maxRadius: maxRadius,
          startAngle: Angle.radians(frame.start),
          sweepAngle: Angle.radians(frame.extent),
          padAngle: gap,
          cornerRadius: cornerRad,
          center: center,
        );
      }
      for (var i = childFrames.length - 1; i >= 0; i--) {
        final child = childFrames[i].node;
        if (child.children.isNotEmpty) {
          stack.add(child);
        }
      }
    }
  }

  List<_PartitionFrame<D>> _partitionChildren({
    required TreeNode<D> node,
    required double parentValue,
    required TreeLayoutRuntime<D, A, NoneLayoutAttr> dr,
    required double start,
    required double extent,
    required double minExtent,
    required double gap,
    required int nextDepth,
  }) {
    final children = _sortedChildren(node);
    final childCount = children.length;
    if (childCount == 0) return const [];

    final validChildren = <TreeNode<D>>[];
    final validAttrs = <PartitionAttrMixin>[];
    final validValues = Float64List(childCount);
    var validCount = 0;
    var childrenSum = 0.0;
    for (var i = 0; i < childCount; i++) {
      final child = children[i];
      final attr = _partitionAttr(dr[child]);
      final value = attr.value;
      if (_validValue(value)) {
        validChildren.add(child);
        validAttrs.add(attr);
        validValues[validCount++] = value;
        childrenSum += value;
      } else {
        _cleanupSubtree(child, dr);
      }
    }
    if (validCount == 0 || !_validValue(childrenSum)) {
      _cleanupChildren(node, dr);
      return const [];
    }

    final sign = extent < 0 ? -1.0 : 1.0;
    final absExtent = extent.abs();
    final gapCount = validCount > 1 ? validCount - 1 : 0;
    final maxGap = gapCount == 0 ? gap : absExtent / (gapCount + 1);
    final safeGap = math.min(math.max(0.0, gap), maxGap);
    final available = math.max(0.0, absExtent - safeGap * gapCount);
    final denom = parentValue > childrenSum ? parentValue : childrenSum;
    if (!_validValue(denom) || available <= 0) {
      _cleanupChildren(node, dr);
      return const [];
    }

    final ratio = (childrenSum / denom).clamp(0.0, 1.0);
    final allocated = available * ratio;
    final occupied = allocated + safeGap * gapCount;
    var cursor = _alignedStart(start, extent, occupied);
    var remaining = allocated;
    final scale = allocated / childrenSum;
    final signedGap = safeGap * sign;

    final frames = <_PartitionFrame<D>>[];
    for (var i = 0; i < validCount; i++) {
      final child = validChildren[i];
      final absChildExtent = i == validCount - 1 ? remaining : validValues[i] * scale;
      final childExtent = absChildExtent * sign;
      final childStart = cursor;
      // 隐藏过小的子项时仍保留其份额，避免改变后续节点的位置与权重比例
      cursor += childExtent + signedGap;
      remaining -= absChildExtent;
      if (!absChildExtent.isFinite || absChildExtent <= 0 || absChildExtent < minExtent) {
        _cleanupSubtree(child, dr);
        continue;
      }

      frames.add(_PartitionFrame(child, validAttrs[i], childStart, childExtent, nextDepth));
    }
    return frames;
  }

  List<TreeNode<D>> _sortedChildren(TreeNode<D> node) {
    final raw = node.children;
    final sort = this.sort;
    if (sort == null || raw.length <= 1) return raw;
    return List<TreeNode<D>>.of(raw, growable: false)..sort(sort);
  }

  double _alignedStart(double start, double extent, double occupied) {
    final sign = extent < 0 ? -1.0 : 1.0;
    final absExtent = extent.abs();
    final blank = math.max(0.0, absExtent - occupied);
    return switch (align) {
      Align.start => start,
      Align.center => start + sign * (blank * 0.5),
      Align.end => start + sign * blank,
    };
  }

  Angle _safeAngleGap(Angle parentSweep, int childCount) {
    if (childCount <= 1) return Angle.zero;
    var gap = angleGap.abs;
    final maxGap = parentSweep / childCount;
    if (gap > maxGap) gap = maxGap;
    return gap;
  }

  void _cleanupChildren(TreeNode<D> node, TreeLayoutRuntime<D, A, NoneLayoutAttr> dr) {
    for (final child in node.children) {
      _cleanupSubtree(child, dr);
    }
  }

  void _cleanupSubtree(TreeNode<D> node, TreeLayoutRuntime<D, A, NoneLayoutAttr> dr) {
    final stack = <TreeNode<D>>[node];
    while (stack.isNotEmpty) {
      final n = stack.removeLast();
      _partitionAttr(dr[n]).clearPartition();
      final children = n.children;
      if (children.isNotEmpty) {
        stack.addAll(children);
      }
    }
  }

  void _initPolarRoot(_PolarMeta meta, TreeLayoutRuntime<D, A, NoneLayoutAttr> dr, TreeNode<D> node) {
    _partitionAttr(dr[node]).setPolarPartition(
      innerRadius: meta.radiusList[0],
      outerRadius: meta.radiusList[1],
      maxRadius: meta.radiusList.last,
      startAngle: startAngle,
      sweepAngle: sweepAngle,
      padAngle: angleGap.abs,
      cornerRadius: corner.abs(),
      center: meta.center,
    );
  }

  _PolarMeta _buildPolarMeta(double width, double height, int depth, int maxDepth, bool isRoot) {
    final size = math.min(width, height);
    final resolvedCenter = Offset(center.first.resolve(width), center.last.resolve(height));
    return _PolarMeta(center: resolvedCenter, radiusList: _buildRadiusList(size, depth, maxDepth, isRoot));
  }

  List<double> _buildRadiusList(double viewSize, int depth, int maxDepth, bool isRoot) {
    if (maxDepth < depth) {
      throw ArgumentError.value(depth, 'depth', 'depth must be less than maxDepth');
    }

    final range = _getRadiusRange(viewSize);
    final minR = range.first;
    final maxR = range.last;
    final levelCount = maxDepth - depth + 1;
    if (levelCount <= 0) return [minR, maxR];

    final fun = radiusFun;
    if (fun == null) {
      final step = (maxR - minR) / levelCount;
      return List<double>.generate(levelCount + 1, (i) => minR + step * i, growable: false);
    }

    final res = <double>[minR];
    var cur = minR;
    for (var d = depth; d <= maxDepth; d++) {
      var diff = fun.call(d, maxDepth, isRoot);
      if (!diff.isFinite || diff < 0) diff = 0;
      cur += diff;
      res.add(cur);
    }

    res[0] = minR;
    res[res.length - 1] = maxR;
    for (var i = 1; i < res.length; i++) {
      if (res[i] < res[i - 1]) res[i] = res[i - 1];
      if (res[i] > maxR) res[i] = maxR;
    }
    return res;
  }

  List<double> _getRadiusRange(double viewSize) {
    var minRadius = 0.0;
    var maxRadius = 0.0;
    if (radius.isEmpty) {
      maxRadius = const Num.percent(0.5).resolve(viewSize);
    } else {
      final vv = viewSize * 0.5;
      minRadius = radius.first.resolve(vv);
      maxRadius = radius.last.resolve(vv);
    }
    if (minRadius < 0) minRadius = 0;
    if (maxRadius <= 0) maxRadius = viewSize * 0.5;
    if (maxRadius < minRadius) {
      final v = maxRadius;
      maxRadius = minRadius;
      minRadius = v;
    }
    return [minRadius, maxRadius];
  }

  PartitionAttrMixin _partitionAttr(A attr) => attr as PartitionAttrMixin;

  bool _validValue(double value) => value.isFinite && value > epsilon;

  double _safeValue(double value) => value.isFinite && value > 0 ? value : 0.0;

  @override
  bool get isDynamicLayout => false;

  @override
  bool get supportChildLayout => true;

  @override
  bool get canDrillDown => true;
}

final class PartitionLayout<D> extends PartitionLayoutBase<D, PartitionAttr> {
  PartitionLayout({
    required super.valueFun,
    required super.coordUsePolar,
    super.align,
    super.valueConflictStrategy,
    super.selfWeight,
    super.epsilon,
    super.isFlame,
    super.itemHeight,
    super.minRectWidth,
    super.verticalPadding,
    super.sort,
    super.center,
    super.radius,
    super.startAngle,
    super.sweepAngle,
    super.angleGap,
    super.corner,
    super.radiusFun,
  });

  @override
  PartitionAttr generateNodeAttr(TreeNode<D> node) => PartitionAttr();
}

final class PartitionAttr extends LayoutAttr with PartitionAttrMixin {
  bool coordUsePolar = false;

  @override
  double value = 0;

  double x = 0;
  double y = 0;
  double width = 0;
  double height = 0;

  double ir = 0;
  double or = 0;
  double maxRadius = 0;
  Angle startAngle = Angle.zero;
  Angle sweepAngle = Angle.zero;
  Angle padAngle = Angle.zero;
  double corner = 0;
  Offset center = Offset.zero;

  double get left => x - width / 2;

  double get top => y - height / 2;

  double get right => x + width / 2;

  double get bottom => y + height / 2;

  @override
  void clearPartition() {
    coordUsePolar = false;
    x = 0;
    y = 0;
    width = 0;
    height = 0;
    ir = 0;
    or = 0;
    maxRadius = 0;
    startAngle = Angle.zero;
    sweepAngle = Angle.zero;
    padAngle = Angle.zero;
    corner = 0;
    center = Offset.zero;
  }

  @override
  void setCartesianPartition({
    required double left,
    required double width,
    required double top,
    required double height,
  }) {
    coordUsePolar = false;
    x = left + width / 2;
    y = top + height / 2;
    this.width = width;
    this.height = height;
  }

  @override
  void setPolarPartition({
    required double innerRadius,
    required double outerRadius,
    required double maxRadius,
    required Angle startAngle,
    required Angle sweepAngle,
    required Angle padAngle,
    required double cornerRadius,
    required Offset center,
  }) {
    coordUsePolar = true;
    ir = innerRadius;
    or = outerRadius;
    this.maxRadius = maxRadius;
    this.startAngle = startAngle;
    this.sweepAngle = sweepAngle;
    this.padAngle = padAngle;
    corner = cornerRadius;
    this.center = center;
  }

  @override
  FutureOr<Shape> toShape(view, element, shapeType, lineStyle, List<double> dash) {
    if (coordUsePolar) {
      return ArcShape(
        innerRadius: ir,
        outRadius: or,
        startAngle: startAngle,
        sweepAngle: sweepAngle,
        center: center,
        padAngle: padAngle,
        padRadius: maxRadius,
        cornerRadius: corner,
        dash: dash,
      );
    }
    return RectShape(left: left, top: top, right: right, bottom: bottom);
  }
}

final class _PartitionFrame<D> {
  final TreeNode<D> node;
  final PartitionAttrMixin attr;
  final double start;
  final double extent;
  final int depth;

  const _PartitionFrame(this.node, this.attr, this.start, this.extent, this.depth);
}

final class _PolarMeta {
  final Offset center;
  final List<double> radiusList;

  const _PolarMeta({required this.center, required this.radiusList});
}
