import 'dart:math' as math;

import 'package:graviz/graviz.dart';
import 'package:graviz_tree/graviz_tree.dart';
import 'package:material_ui/material_ui.dart' show EdgeInsets, Size, VoidCallback, Widget;

import 'controls.dart';

/// 面板只保存本页的调节值。原始布局同时提供示例默认值和重置依据。
class LayoutControls<D> {
  final RectTreeLayout<D> initial;
  final bool comparison;
  final bool dense;
  late Direction direction;
  late double nodeGap = initial.nodeGap ?? 8;
  late double levelGap = initial.levelGap ?? 40;
  late bool alignLeaves;
  late bool clockwise;
  late bool useTidy;
  late double rotate, sweep;
  late IndentType indent;
  late IndentedSplitMode splitMode;
  late MindMapBalanceMode balance;
  late bool keepOrder;
  late double spine, rib, firstRib;
  late bool alternate;
  late TreeFitMode fit;
  bool fixed = false;
  double separation = 1;
  bool get horizontal => direction == Direction.ltr || direction == Direction.rtl;
  bool get pointTree => switch (initial) {
    ClusterLayout<D>() || TidyTreeLayout<D>(mode: TidyTreeMode.uniform) => true,
    _ => false,
  };

  LayoutControls(this.initial, {required this.dense, required this.comparison}) {
    switch (initial) {
      case TidyTreeLayout<D> l:
        direction = l.direction;
        fit = l.fitMode;
      case ClusterLayout<D> l:
        direction = l.direction;
        alignLeaves = l.alignLeaves;
      case TreeIndentedLayout<D> l:
        direction = l.direction;
        fit = l.fitMode;
        indent = l.indentType;
        splitMode = l.splitMode;
        keepOrder = l.keepChildOrderInSplit;
      case TreeMindMapLayout<D> l:
        fit = l.fitMode;
        balance = l.balanceMode;
        keepOrder = l.keepOrder;
      case TreeFishboneLayout<D> l:
        fit = l.fitMode;
        spine = l.spineGap;
        rib = l.ribGap;
        firstRib = l.rootToFirstRibGap;
        alternate = l.alternateRibs;
      case TreeRadialLayout<D> l:
        rotate = l.rotateAngle.degrees;
        sweep = l.sweepAngle.degrees;
        clockwise = l.clockwise;
        useTidy = l.useTidy;
    }
    if (pointTree) {
      nodeGap = dense ? 12 : 32;
      levelGap = dense ? 200 : 144;
    }
  }

  List<Widget> controls(void Function(VoidCallback) change) {
    final l = initial;
    return [
      section('布局'),
      if (l is TreeRadialLayout<D>) ...[
        choice('布局方向', clockwise, const {
          true: '顺时针',
          false: '逆时针',
        }, (v) => change(() => clockwise = v)),
        if (!comparison)
          choice('径向布局', useTidy, const {
            false: '聚类树',
            true: '整齐树',
          }, (v) => change(() => useTidy = v)),
        slider('旋转角度', rotate, (v) => change(() => rotate = v), min: -180, max: 180, unit: '°'),
        slider('展开角度', sweep, (v) => change(() => sweep = v), min: 60, max: 360, unit: '°'),
      ],
      if (l is TidyTreeLayout<D> || l is ClusterLayout<D> || l is TreeIndentedLayout<D>)
        choice('布局方向', direction, {
          if (l is TreeIndentedLayout<D>) Direction.h: '左右分栏',
          Direction.ltr: '从左到右',
          Direction.rtl: '从右到左',
          if (!dense && l is! TreeIndentedLayout<D>) ...{
            Direction.ttb: '从上到下',
            Direction.btt: '从下到上',
          },
        }, (v) => change(() => direction = v)),
      if (l is ClusterLayout<D>) toggle('叶节点对齐', alignLeaves, (v) => change(() => alignLeaves = v)),
      if (l is TreeIndentedLayout<D>) ...[
        choice('缩进方式', indent, const {
          IndentType.abut: '沿节点边缘',
          IndentType.align: '固定步长',
        }, (v) => change(() => indent = v)),
        if (direction == Direction.h)
          choice('分栏依据', splitMode, const {
            IndentedSplitMode.nodeCount: '节点总数',
            IndentedSplitMode.leafCount: '叶节点数',
          }, (v) => change(() => splitMode = v)),
      ],
      if (l is TreeMindMapLayout<D>)
        choice('平衡依据', balance, const {
          MindMapBalanceMode.nodeCount: '节点总数',
          MindMapBalanceMode.leafCount: '叶节点数',
          MindMapBalanceMode.childCount: '直接子节点数',
        }, (v) => change(() => balance = v)),
      if (l is TreeMindMapLayout<D> || l is TreeIndentedLayout<D> && direction == Direction.h)
        toggle('保持分支顺序', keepOrder, (v) => change(() => keepOrder = v)),
      if (l is TreeFishboneLayout<D>)
        toggle('上下交替分配', alternate, (v) => change(() => alternate = v)),
      if (pointTree)
        choice('间距模式', fixed, const {false: '自动铺满', true: '固定间距'}, (v) => change(() => fixed = v))
      else if (l is! TreeRadialLayout<D>)
        choice('画布适配', fit, const {
          TreeFitMode.stretch: '铺满画布',
          TreeFitMode.contain: '等比适配',
        }, (v) => change(() => fit = v)),
      if (pointTree || l is TreeRadialLayout<D>)
        slider(
          '分支间距倍率',
          separation,
          (v) => change(() => separation = v),
          min: .5,
          max: 2,
          unit: ' ×',
          digits: 2,
        ),
      if (!pointTree || fixed) ...[
        if (l is! TreeRadialLayout<D>)
          slider(
            l is TreeIndentedLayout<D> && indent == IndentType.align ? '缩进步长' : '节点间距',
            nodeGap,
            (v) => change(() => nodeGap = v),
            min: pointTree ? 8 : 2,
            max: l is TreeIndentedLayout<D>
                ? 144
                : dense
                ? 32
                : 72,
          ),
        slider(
          '层级间距',
          levelGap,
          (v) => change(() => levelGap = v),
          min: l is TreeFishboneLayout<D>
              ? 64
              : l is TreeRadialLayout<D>
              ? 36
              : pointTree
              ? 48
              : 4,
          max: l is TreeRadialLayout<D>
              ? l.levelGap!
              : l is TreeIndentedLayout<D>
              ? 48
              : dense
              ? 360
              : 220,
        ),
      ],
      if (l is TreeFishboneLayout<D>) ...[
        slider('主轴列间距', spine, (v) => change(() => spine = v), min: 8, max: 150),
        slider('鱼刺距主轴', rib, (v) => change(() => rib = v), min: 48, max: 200),
        slider('首列间距', firstRib, (v) => change(() => firstRib = v), min: 8, max: 180),
      ],
    ];
  }

  RectTreeLayout<D> layout() {
    final l = initial;
    final base = switch (l) {
      ClusterLayout<D>() => l.splitFun,
      TidyTreeLayout<D>() => l.splitFun,
      TreeRadialLayout<D>() => l.splitFun,
      _ => null,
    };
    final factor = separation;
    double split(TreeNode<D> a, TreeNode<D> b) {
      final same = identical(a.parent, b.parent);
      return (base?.call(a, b) ?? (same ? 1.0 : 2.0)) * (same ? 1.0 : factor);
    }

    return switch (l) {
      TidyTreeLayout<D>() => TidyTreeLayout<D>(
        mode: l.mode,
        direction: direction,
        fitMode: fixed ? TreeFitMode.none : fit,
        padding: l.padding,
        nodeSize: l.nodeSize,
        sizeFun: l.sizeFun,
        nodeGap: nodeGap,
        levelGap: levelGap,
        splitFun: pointTree ? split : l.splitFun,
      ),
      ClusterLayout<D>() => _ClusterPreview<D>(
        direction: direction,
        padding: l.padding,
        nodeSize: l.nodeSize,
        sizeFun: l.sizeFun,
        nodeGap: nodeGap,
        levelGap: levelGap,
        alignLeaves: alignLeaves,
        useCompactGap: fixed,
        splitFun: split,
      ),
      TreeRadialLayout<D>() => TreeRadialLayout<D>(
        nodeSize: l.nodeSize,
        sizeFun: l.sizeFun,
        levelGap: levelGap,
        splitFun: split,
        clockwise: clockwise,
        useTidy: useTidy,
        rotateAngle: Angle.degrees(rotate),
        sweepAngle: Angle.degrees(sweep),
      ),
      TreeIndentedLayout<D>() => TreeIndentedLayout<D>(
        direction: direction,
        fitMode: fit,
        padding: l.padding,
        nodeSize: l.nodeSize,
        nodeGap: nodeGap,
        levelGap: levelGap,
        indentType: indent,
        splitMode: splitMode,
        keepChildOrderInSplit: keepOrder,
      ),
      TreeMindMapLayout<D>() => TreeMindMapLayout<D>(
        fitMode: fit,
        padding: l.padding,
        nodeSize: l.nodeSize,
        nodeGap: nodeGap,
        levelGap: levelGap,
        balanceMode: balance,
        keepOrder: keepOrder,
      ),
      TreeFishboneLayout<D>() => TreeFishboneLayout<D>(
        fitMode: fit,
        padding: l.padding,
        nodeSize: l.nodeSize,
        nodeGap: nodeGap,
        levelGap: levelGap,
        spineGap: spine,
        ribGap: rib,
        rootToFirstRibGap: firstRib,
        alternateRibs: alternate,
      ),
      _ => throw UnsupportedError('Unsupported tree example: ${l.runtimeType}'),
    };
  }

  // 固定步长可能超出默认画布，扩大内容区域，保留缩放查看细节的能力。
  Size canvasSize(Size size, Tree<D> tree, EdgeInsets padding) {
    if (initial is TreeIndentedLayout<D> && direction != Direction.h) {
      return Size(size.width, size.height * 2);
    }
    if (!fixed || tree.root == null) return size;
    final l = initial;
    final gutter = switch (l) {
      TidyTreeLayout<D>() => l.padding,
      ClusterLayout<D>() => l.padding,
      _ => 0.0,
    };
    final depth = tree.root!.height * levelGap;
    var breadth = 0.0;
    TreeNode<D>? last;
    for (final node in tree.leaves) {
      if (last != null) {
        final gap = l is ClusterLayout<D> ? l.splitFun(node, last) : 2.0;
        breadth += nodeGap * (node.parent == last.parent ? 1 : gap * separation);
      }
      last = node;
    }
    final margin = 2 * gutter + 32;
    return Size(
      math.max(size.width, (horizontal ? depth : breadth) + margin + padding.horizontal),
      math.max(size.height, (horizontal ? breadth : depth) + margin + padding.vertical),
    );
  }
}

// 固定间距的聚类树以根节点为原点。只做平移，将负坐标的分支放回画布内。
class _ClusterPreview<D> extends ClusterLayout<D> {
  _ClusterPreview({
    super.direction,
    super.padding,
    super.nodeSize,
    super.sizeFun,
    super.nodeGap,
    super.levelGap,
    super.alignLeaves,
    super.useCompactGap,
    super.splitFun,
  });

  @override
  void onLayout(
    CoreMarkView view,
    TreeLayoutRuntime<D, Rect2LayoutAttr, LineLayoutAttr> dr,
    LayoutCallback ref,
  ) {
    if (!useCompactGap) return super.onLayout(view, dr, ref);
    final attrs = layoutNodes(view, dr, dr.data, padding);
    fitRect2Attrs(attrs: attrs, viewSize: view.size, fitMode: TreeFitMode.none);
    syncLineEdges(dr);
  }
}
