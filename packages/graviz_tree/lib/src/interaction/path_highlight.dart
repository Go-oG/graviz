import 'package:graviz/graviz.dart';

import '../basic_tree.dart';
import '../layout/tree/edge_shape.dart';
import '../layout/tree/link_style.dart';
import '../runtime.dart';
import 'models.dart';
import 'state_interaction.dart';

/// 连续选择两个节点，高亮经过最近公共祖先的唯一路径
class TreePathHighlightInteraction<D> extends TreeStateInteraction<D> {
  BaseTreeView<D, BaseTreeMark<D>>? _targetView;
  String? _startId;
  String? _endId;
  List<TreeNode<D>> _path = const [];

  final PaintStyle? pathStyle;
  final TreeLinkStyle pathDecoration;
  final List<double> dash;
  MergedTreePathShape? _merged;

  TreePathHighlightInteraction({
    this.pathStyle,
    this.pathDecoration = const TreeLinkStyle(TreeLink.straight),
    this.dash = const [],
    super.markId,
    super.enable,
    super.hitStrategy,
    super.activeState,
    super.inactiveState,
    super.dimOthers,
    super.events = const [TriggerEvent.tap],
  });

  List<TreeNode<D>> get path => List.unmodifiable(_path);

  bool showPath(
    BaseTreeView<D, BaseTreeMark<D>> view,
    TreeNode<D> start,
    TreeNode<D> end,
  ) {
    if (!enable || !view.isRenderNode(start) || !view.isRenderNode(end)) {
      return false;
    }
    final nodes = treeNodePath(start, end);
    if (nodes.isEmpty) return false;
    _releasePath();
    _targetView = view;
    _startId = view.renderData!.nodeIdGetter(start);
    _endId = view.renderData!.nodeIdGetter(end);
    _path = nodes;
    _syncPath(view);
    replaceHighlightedNodes(view, nodes.where(view.isRenderNode));
    return true;
  }

  void _releasePath() {
    _targetView?.setPathLayer(this, null);
    _merged?.dispose();
    _merged = null;
  }

  void _syncPath(BaseTreeView<D, BaseTreeMark<D>> view) {
    final style = pathStyle;
    final runtime = view.renderData;
    if (style == null || runtime == null) return;
    _releasePath();
    final shape = MergedTreePathShape.fromNodes(
      runtime,
      _path,
      dash: dash,
      decoration: pathDecoration,
    );
    _merged = shape;
    if (shape.curves.isEmpty) return;
    view.setPathLayer(this, (canvas, viewport) {
      if (_path.every(view.isRenderNode)) shape.draw(canvas, viewport, style);
    });
  }

  /// Pass a ticker's travelled distance to animate a continuous dashed path.
  void setDashOffset(double offset) {
    final shape = _merged;
    if (shape == null || !offset.isFinite || offset == shape.dashOffset) return;
    shape.dashOffset = offset;
    _targetView?.requestPathRepaint();
  }

  @override
  void onDetach(Context context) {
    clear();
    super.onDetach(context);
  }

  void clear() {
    _releasePath();
    _targetView = null;
    _startId = null;
    _endId = null;
    _path = const [];
    clearHighlight();
  }

  @override
  void onTap(Context c, GestureEvent event) {
    if (!hitTest(c, event.position)) return;
    final hit = hitNode(c, event.position);
    if (hit == null) {
      clear();
      return;
    }
    final startId = _startId;
    final start =
        identical(hit.view, _targetView) && startId != null && _endId == null
        ? hit.runtime.nodeOfId(startId)
        : null;
    if (start == null) {
      _releasePath();
      _targetView = hit.view;
      _startId = hit.runtime.nodeIdGetter(hit.node);
      _endId = null;
      _path = [hit.node];
      replaceHighlightedNodes(hit.view, _path);
    } else {
      showPath(hit.view, start, hit.node);
    }
  }

  @override
  void onTreeLayoutChanged(BaseTreeView<D, BaseTreeMark<D>> view) {
    if (identical(view, _targetView)) {
      invalidateHighlightCache();
      final startId = _startId;
      final endId = _endId;
      final runtime = view.renderData;
      final start = startId == null ? null : runtime?.nodeOfId(startId);
      final end = endId == null ? null : runtime?.nodeOfId(endId);
      if (view.isDisposed ||
          start == null ||
          !view.isRenderNode(start) ||
          (endId != null && (end == null || !view.isRenderNode(end)))) {
        clear();
        return;
      }
      _path = end == null ? [start] : treeNodePath(start, end);
      _syncPath(view);
      replaceHighlightedNodes(view, _path.where(view.isRenderNode));
      return;
    }
    super.onTreeLayoutChanged(view);
  }
}

/// Curves are reversed when climbing from a child to its parent. Fill any
/// clipped port gap explicitly so one contour carries the entire dash phase.
final class MergedTreePathShape extends TreeEdgeShape {
  MergedTreePathShape(super.curves, {super.dash, super.linkStyle});

  static MergedTreePathShape fromNodes<D>(
    TreeLayoutRuntime<D, LayoutAttr, LayoutAttr> runtime,
    List<TreeNode<D>> nodes, {
    List<double> dash = const [],
    TreeLinkStyle decoration = const TreeLinkStyle(TreeLink.straight),
  }) {
    final curves = <Curve>[];
    for (var i = 1; i < nodes.length; i++) {
      final a = nodes[i - 1];
      final b = nodes[i];
      final up = identical(a.parent, b);
      final shape = runtime.edgeMap[up ? b : a]?[up ? a : b]?.shape;
      if (shape == null || shape is EmptyShape) {
        return MergedTreePathShape(const []);
      }
      final segments = up ? shape.segments.reversed : shape.segments;
      for (final segment in segments) {
        if (segment == null) continue;
        final curve = up ? segment.reversed : segment;
        if (curves.isNotEmpty && curves.last.end != curve.start) {
          curves.add(CurveUtil.ofLine(curves.last.end, curve.start));
        }
        curves.add(curve);
      }
    }
    return MergedTreePathShape(curves, dash: dash, linkStyle: decoration);
  }
}
