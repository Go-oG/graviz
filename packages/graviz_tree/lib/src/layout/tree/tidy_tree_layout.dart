import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';

import 'buchheim.dart';
import 'tidy/core/inner_tidy_layout.dart' as tidy;
import 'tidy/core/node.dart' as tidy;

enum TidyTreeMode { uniform, layered, nonLayered }

/// 紧凑树布局统一入口。
/// - [TidyTreeMode.uniform]：按点间距排列（D3 Buchheim tidy），节点尺寸不随视图缩放。
/// - [TidyTreeMode.layered]：按节点宽高分层紧凑排列，支持 [levelAlign]。
/// - [TidyTreeMode.nonLayered]：允许不等高相邻子树跨层紧密嵌合（van der Ploeg 2014）。
class TidyTreeLayout<D> extends RectTreeLayout<D> {
  final TidyTreeMode mode;
  final Direction direction;
  final TreeFitMode fitMode;
  final double padding;
  final Align levelAlign;
  final Fun3<TreeNode<D>, TreeNode<D>, double>? splitFun;

  late final BuchheimEngine<D> _buchheim = BuchheimEngine<D>();
  final _scratch = <tidy.TidyNode>[];
  late final _nonLayeredEngine = tidy.InnerTidyLayout(
    parentChildMargin: levelGap ?? 40,
    peerMargin: nodeGap ?? 8,
  );

  TidyTreeLayout({
    this.mode = TidyTreeMode.layered,
    this.direction = Direction.ttb,
    this.fitMode = TreeFitMode.contain,
    this.padding = 0,
    this.levelAlign = Align.start,
    this.splitFun,
    super.nodeSize,
    super.sizeFun,
    super.nodeGap,
    super.nodeGapFun,
    super.levelGap,
    super.levelGapFun,
    super.center,
    LineStyle? lineStyle,
  }) : super(lineStyle: lineStyle ?? _defaultLinks(mode)) {
    if (levelAlign != Align.start && mode != TidyTreeMode.layered) {
      throw ArgumentError('levelAlign applies to layered layout only');
    }
    if (mode == TidyTreeMode.nonLayered && splitFun != null) {
      throw ArgumentError('Use nodeGap for non-layered layout');
    }
    if (mode == TidyTreeMode.nonLayered &&
        (nodeGapFun != null || levelGapFun != null)) {
      throw ArgumentError(
        'Use fixed nodeGap and levelGap for non-layered layout',
      );
    }
  }

  TidyTreeLayout.uniform({
    Direction direction = Direction.ttb,
    TreeFitMode fitMode = TreeFitMode.contain,
    double padding = 0,
    Fun3<TreeNode<D>, TreeNode<D>, double>? splitFun,
    Size? nodeSize = const Size.square(8),
    Fun2<TreeNode<D>, Size>? sizeFun,
    double? nodeGap = 8,
    double? levelGap = 40,
    List<Num> center = const [Num.percent(0.5), Num.percent(0.5)],
    LineStyle? lineStyle,
  }) : this(
         mode: TidyTreeMode.uniform,
         direction: direction,
         fitMode: fitMode,
         padding: padding,
         splitFun: splitFun,
         nodeSize: nodeSize,
         sizeFun: sizeFun,
         nodeGap: nodeGap,
         levelGap: levelGap,
         center: center,
         lineStyle: lineStyle,
       );

  TidyTreeLayout.layered({
    Direction direction = Direction.ttb,
    TreeFitMode fitMode = TreeFitMode.contain,
    double padding = 0,
    Align levelAlign = Align.start,
    Fun3<TreeNode<D>, TreeNode<D>, double>? splitFun,
    Size? nodeSize = const Size.square(8),
    Fun2<TreeNode<D>, Size>? sizeFun,
    double? nodeGap = 8,
    Fun3<TreeNode<D>, TreeNode<D>, double>? nodeGapFun,
    double? levelGap = 40,
    Fun3<int, int, double>? levelGapFun,
    List<Num> center = const [Num.percent(0.5), Num.percent(0.5)],
    LineStyle? lineStyle,
  }) : this(
         mode: TidyTreeMode.layered,
         direction: direction,
         fitMode: fitMode,
         padding: padding,
         levelAlign: levelAlign,
         splitFun: splitFun,
         nodeSize: nodeSize,
         sizeFun: sizeFun,
         nodeGap: nodeGap,
         nodeGapFun: nodeGapFun,
         levelGap: levelGap,
         levelGapFun: levelGapFun,
         center: center,
         lineStyle: lineStyle,
       );

  TidyTreeLayout.nonLayered({
    Direction direction = Direction.ttb,
    TreeFitMode fitMode = TreeFitMode.contain,
    double padding = 8,
    Size? nodeSize = const Size.square(24),
    Fun2<TreeNode<D>, Size>? sizeFun,
    double? nodeGap = 16,
    double? levelGap = 160,
    List<Num> center = const [Num.percent(0.5), Num.percent(0.5)],
    LineStyle? lineStyle,
  }) : this(
         mode: TidyTreeMode.nonLayered,
         direction: direction,
         fitMode: fitMode,
         padding: padding,
         nodeSize: nodeSize,
         sizeFun: sizeFun,
         nodeGap: nodeGap,
         levelGap: levelGap,
         center: center,
         lineStyle: lineStyle,
       );

  static TreeLinkStyle _defaultLinks(TidyTreeMode mode) => switch (mode) {
    TidyTreeMode.uniform => TreeLinkStyle.smooth,
    TidyTreeMode.layered => const TreeLinkStyle(
      TreeLink.elbow,
      anchor: EdgeAnchorMode.directionSide,
      cornerRadius: 5,
    ),
    TidyTreeMode.nonLayered => const TreeLinkStyle(
      TreeLink.cubic,
      anchor: EdgeAnchorMode.directionSide,
    ),
  };

  static double _defaultSplit<T>(TreeNode<T> a, TreeNode<T> b) =>
      identical(a.parent, b.parent) ? 1.0 : 2.0;

  @override
  bool get supportChildLayout => false;

  @override
  bool get canDrillDown => false;

  @override
  bool get horizontalLinks =>
      direction == Direction.ltr ||
      direction == Direction.rtl ||
      direction == Direction.h;

  bool get _isVertical => !horizontalLinks;

  @override
  void onLayout(
    CoreMarkView view,
    TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> layout,
    _,
  ) {
    layoutNodes(view, layout);
    syncLineEdges(layout);
  }

  /// 仅计算节点位置（不含连线同步），供组合布局复用
  List<Rect2LayoutAttr> layoutNodes(
    CoreMarkView view,
    TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> layout,
  ) {
    final root = layout.layoutRoot;
    if (root == null) return const [];
    return switch (mode) {
      TidyTreeMode.uniform => _layoutUniform(view, layout, root),
      TidyTreeMode.layered => _layoutLayered(view, layout, root),
      TidyTreeMode.nonLayered => _layoutNonLayered(view, layout, root),
    };
  }

  List<Rect2LayoutAttr> _layoutUniform(
    CoreMarkView view,
    TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> layout,
    TreeNode<D> root,
  ) {
    final attrs = _buchheim.layout(
      layout,
      root,
      prepare: sizeFun == null
          ? null
          : (node, attr) {
              final size = getNodeSize(node);
              attr.width = size.width;
              attr.height = size.height;
            },
      separation: (a, b, _, _) => _safeSplit(a, b),
    );
    var minX = double.infinity;
    var maxX = double.negativeInfinity;
    for (final attr in attrs) {
      if (attr.x < minX) minX = attr.x;
      if (attr.x > maxX) maxX = attr.x;
    }
    _fitUniformAttrs(attrs, minX, maxX, 0, attrs.last.y, view);
    return attrs;
  }

  void _fitUniformAttrs(
    List<Rect2LayoutAttr> attrs,
    double minX,
    double maxX,
    double minY,
    double maxY,
    CoreMarkView view,
  ) {
    final pad = padding < 0 ? 0.0 : padding;
    final vertical = _isVertical;
    final rawW = vertical ? view.width : view.height;
    final rawH = vertical ? view.height : view.width;
    final availW = math.max(0.0, rawW - 2 * pad);
    final availH = math.max(0.0, rawH - 2 * pad);
    final spanX = math.max(1e-9, maxX - minX);
    final spanY = math.max(1e-9, maxY - minY);

    var sx = 1.0;
    var sy = 1.0;
    var offsetX = 0.0;
    var offsetY = 0.0;
    switch (fitMode) {
      case TreeFitMode.none:
        sx = nodeGap ?? 8;
        sy = levelGap ?? 40;
      case TreeFitMode.stretch:
        sx = availW / spanX;
        sy = availH / spanY;
        offsetX = (availW - (maxX - minX) * sx) * 0.5;
        offsetY = (availH - (maxY - minY) * sy) * 0.5;
      case TreeFitMode.contain:
        final s = math.min(availW / spanX, availH / spanY);
        sx = s;
        sy = s;
        offsetX = (availW - (maxX - minX) * sx) * 0.5;
        offsetY = (availH - (maxY - minY) * sy) * 0.5;
    }

    final baseX = pad + offsetX - minX * sx;
    final baseY = pad + offsetY - minY * sy;
    switch (direction) {
      case Direction.ttb:
      case Direction.v:
        for (var i = 0; i < attrs.length; i++) {
          final lr = attrs[i];
          lr.x = baseX + lr.x * sx;
          lr.y = baseY + lr.y * sy;
        }
      case Direction.btt:
        for (var i = 0; i < attrs.length; i++) {
          final lr = attrs[i];
          lr.x = baseX + lr.x * sx;
          lr.y = rawH - (baseY + lr.y * sy);
        }
      case Direction.ltr:
      case Direction.h:
        for (var i = 0; i < attrs.length; i++) {
          final lr = attrs[i];
          final x = baseX + lr.x * sx;
          final y = baseY + lr.y * sy;
          lr.x = y;
          lr.y = x;
        }
      case Direction.rtl:
        for (var i = 0; i < attrs.length; i++) {
          final lr = attrs[i];
          final x = baseX + lr.x * sx;
          final y = baseY + lr.y * sy;
          lr.x = rawH - y;
          lr.y = x;
        }
    }
  }

  List<Rect2LayoutAttr> _layoutLayered(
    CoreMarkView view,
    TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> dr,
    TreeNode<D> root,
  ) {
    final vertical = _isVertical;
    final sign = direction == Direction.rtl || direction == Direction.btt
        ? -1
        : 1;
    double breadth(Rect2LayoutAttr a) => vertical ? a.width : a.height;
    double thickness(Rect2LayoutAttr a) => vertical ? a.height : a.width;
    final levels = <double>[];
    final split = splitFun;
    final baseGap = nodeGap ?? 8;
    final attrs = _buchheim.layout(
      dr,
      root,
      prepare: (node, attr) {
        final size = getNodeSize(node);
        attr.width = size.width;
        attr.height = size.height;
        final d = node.depth - root.depth;
        if (levels.length <= d) levels.add(0);
        levels[d] = math.max(levels[d], thickness(attr));
      },
      separation: (a, b, u, v) {
        final gap = nodeGapFun != null
            ? nodeGapFun!(a, b)
            : split != null
            ? baseGap * _safeSplit(a, b)
            : baseGap;
        return (breadth(u) + breadth(v)) * 0.5 + gap;
      },
    );

    final starts = <double>[0];
    for (var i = 1; i < levels.length; i++) {
      starts.add(starts.last + levels[i - 1] + getLevelGap(i - 1, i));
    }
    var left = double.infinity;
    var top = double.infinity;
    for (final attr in attrs) {
      final d = attr.y.toInt();
      final half = thickness(attr) * 0.5;
      final offset = levelAlign == Align.center
          ? levels[d] * 0.5
          : levelAlign == Align.start
          ? half
          : levels[d] - half;
      final y = sign * (starts[d] + offset);
      attr.y = vertical ? y : attr.x;
      if (!vertical) attr.x = y;
      left = math.min(left, attr.left);
      top = math.min(top, attr.top);
    }
    if (fitMode == TreeFitMode.none) {
      final pad = math.max(0.0, padding);
      for (final attr in attrs) {
        attr.x += pad - left;
        attr.y += pad - top;
      }
    } else {
      fitRect2Attrs(
        attrs: attrs,
        viewSize: view.size,
        fitMode: fitMode,
        padding: padding,
      );
    }
    return attrs;
  }

  List<Rect2LayoutAttr> _layoutNonLayered(
    CoreMarkView view,
    TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> dr,
    TreeNode<D> root,
  ) {
    final vertical = _isVertical;
    final nodes = <TreeNode<D>>[root];
    final attrs = <Rect2LayoutAttr>[];
    void append(TreeNode<D> node, tidy.TidyNode? parent) {
      final size = getNodeSize(node);
      final w = size.width.isFinite && size.width > 0 ? size.width : 24.0;
      final h = size.height.isFinite && size.height > 0 ? size.height : 24.0;
      final i = attrs.length;
      if (i == _scratch.length) _scratch.add(tidy.TidyNode());
      final current = _scratch[i]
        ..reset(parent, vertical ? w : h, vertical ? h : w);
      parent?.children.add(current);
      attrs.add(dr[node]);
    }

    append(root, null);
    for (var i = 0; i < nodes.length; i++) {
      for (final child in dr.childrenOf(nodes[i])) {
        nodes.add(child);
        append(child, _scratch[i]);
      }
    }
    _scratch.length = nodes.length;
    _nonLayeredEngine.layout(_scratch);
    _applyNonLayeredResult(view, _scratch, attrs);
    return attrs;
  }

  void _applyNonLayeredResult(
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

    if (!left.isFinite ||
        !right.isFinite ||
        !top.isFinite ||
        !bottom.isFinite) {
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
      case TreeFitMode.contain:
        final scale = math.min(
          availableWidth / spanWidth,
          availableHeight / spanHeight,
        );
        scaleX = scale;
        scaleY = scale;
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
    }
  }

  double _safeSplit(TreeNode<D> a, TreeNode<D> b) {
    final v = (splitFun ?? _defaultSplit)(a, b);
    if (!v.isFinite || v <= 0) return 1.0;
    return v;
  }
}
