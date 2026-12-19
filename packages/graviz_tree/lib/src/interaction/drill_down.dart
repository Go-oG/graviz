import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult;
import 'package:graviz/graviz.dart';

import '../basic_tree.dart';
import 'hit_test.dart';
import 'models.dart';
import 'tree_interaction.dart';

/// 使用统一命中结果驱动下钻，并丢弃过期的异步请求
class DrillDownInteraction<D> extends TreeInteraction<D> {
  DrillDownInteraction({
    super.enable,
    super.markId,
    super.hitStrategy,
    super.events = const [TriggerEvent.tap],
    this.onBeforeDrillDown,
    this.onAfterDrillDown,
    this.onMissTap,
    this.replaceRootWhenTapped = true,
    this.clearStackWhenTargetChanged = true,
    this.leafBehavior = TreeLeafDrillBehavior.parent,
  });

  /// 下钻前钩子，返回 false 则取消本次下钻
  final FutureOr<bool> Function(
    Context c,
    BaseTreeView<D, BaseTreeMark<D>> view,
    LeafElement element,
    TreeNode<D> node,
  )?
  onBeforeDrillDown;

  /// 下钻状态更新后的回调，布局完成由视图的 layoutChanges 通知
  final FutureOr<void> Function(
    Context c,
    BaseTreeView<D, BaseTreeMark<D>> view,
    LeafElement element,
    TreeNode<D> node,
  )?
  onAfterDrillDown;

  final void Function()? onMissTap;
  final bool replaceRootWhenTapped;
  final bool clearStackWhenTargetChanged;
  final TreeLeafDrillBehavior leafBehavior;
  BaseTreeView<D, BaseTreeMark<D>>? _targetView;
  TreeDrillController<D>? _controller;
  int _operation = 0;

  List<TreeNode<D>?> get drillStack => _controller?.drillStack ?? const [];

  List<TreeNode<D>> get breadcrumb => _controller?.breadcrumb ?? const [];

  bool get canDrillUp => _controller?.canDrillUp == true;

  bool get hasDrilled => _controller?.hasDrilled == true;

  TreeNode<D>? get currentRoot => _controller?.currentRoot;

  @override
  void onInit(Context context) {
    super.onInit(context);
    findTreeView(context);
  }

  @override
  Iterable<BaseTreeView<D, BaseTreeMark<D>>> treeViews(Context c) => super
      .treeViews(c)
      .where((view) => view.mark.transformLayout.canDrillDown);

  @override
  void onTap(Context c, GestureEvent event) => _handleTap(c, event);

  @override
  void onDoubleTap(Context c, GestureEvent event) => _handleTap(c, event);

  @override
  void onLongPressStart(Context c, GestureEvent event) => _handleTap(c, event);

  @override
  KeyEventResult onKeyDown(Context c, KeyDownEvent event) {
    if (enable &&
        (event.logicalKey == LogicalKeyboardKey.escape ||
            event.logicalKey == LogicalKeyboardKey.backspace)) {
      final view = findTreeView(c);
      if (view?.mark.drillController.canDrillUp == true) {
        unawaited(drillUp(c));
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  Future<void> drillUp(Context c) async {
    if (!enable || isDisposed) return;
    _operation++;
    final view = findTreeView(c);
    if (view != null) {
      await applyDrillUp(c, view, view.mark.drillController.currentRoot);
    }
  }

  Future<void> reset(Context c) async {
    if (!enable || isDisposed) return;
    _operation++;
    final view = findTreeView(c);
    if (view != null) await applyReset(c, view);
  }

  bool drillToAncestor(Context c, TreeNode<D> node) {
    if (!enable || isDisposed) return false;
    _operation++;
    return findTreeView(c)?.mark.drillController.drillToAncestor(node) ?? false;
  }

  void _handleTap(Context c, GestureEvent event) {
    if (!hitTest(c, event.position)) return;
    final operation = ++_operation;
    final hit = hitNode(c, event.position);
    if (hit == null) {
      onMissTap?.call();
      return;
    }
    final resetStack =
        clearStackWhenTargetChanged &&
        _targetView != null &&
        !identical(_targetView, hit.view);
    _bindTargetView(hit.view);
    var node = hit.node;
    if (!node.hasChildren) {
      if (leafBehavior == TreeLeafDrillBehavior.ignore || node.parent == null) {
        return;
      }
      node = node.parent!;
    }
    if (!hit.view.isRenderNode(node) || !node.hasChildren) return;
    final visibleRoot =
        hit.view.effectiveStartRenderNode() ?? hit.runtime.data.root;
    if (identical(visibleRoot, node)) return;
    unawaited(
      _performDrillDown(c, hit, node, operation, resetStack).catchError((
        Object e,
        StackTrace s,
      ) {
        logE(e, s);
      }),
    );
  }

  Future<void> _performDrillDown(
    Context c,
    TreeNodeHitResult<D> hit,
    TreeNode<D> node,
    int operation,
    bool resetStack,
  ) async {
    final element = hit.runtime.element(node);
    if (element == null || !replaceRootWhenTapped) return;
    final before =
        await onBeforeDrillDown?.call(c, hit.view, element, node) ?? true;
    if (!before ||
        !enable ||
        isDisposed ||
        c.isDisposed ||
        operation != _operation ||
        !hit.isCurrent ||
        !identical(c.viewManager.markViewMap[hit.view.mark], hit.view)) {
      return;
    }
    if (resetStack) hit.view.mark.drillController.reset();
    await applyRootNode(c, hit.view, node);
    if (!isDisposed && operation == _operation) {
      await onAfterDrillDown?.call(c, hit.view, element, node);
    }
  }

  BaseTreeView<D, BaseTreeMark<D>>? findTreeView(Context c) {
    final views = treeViews(c).toList();
    final target = _targetView;
    if (target != null && views.contains(target)) return target;
    if (views.isEmpty) {
      _targetView = null;
      _controller = null;
      return null;
    }
    _bindTargetView(views.first);
    return _targetView;
  }

  void _bindTargetView(BaseTreeView<D, BaseTreeMark<D>> view) {
    if (identical(_targetView, view)) return;
    _targetView = view;
    _controller = view.mark.drillController;
  }

  FutureOr<void> applyRootNode(
    Context c,
    BaseTreeView<D, BaseTreeMark<D>> view,
    TreeNode<D> node,
  ) {
    view.mark.drillController.drillTo(node);
  }

  FutureOr<void> applyDrillUp(
    Context c,
    BaseTreeView<D, BaseTreeMark<D>> view,
    TreeNode<D>? node,
  ) {
    view.mark.drillController.drillUp();
  }

  FutureOr<void> applyReset(Context c, BaseTreeView<D, BaseTreeMark<D>> view) {
    view.mark.drillController.reset();
  }

  FutureOr<void> requestRebuild(
    Context c,
    BaseTreeView<D, BaseTreeMark<D>> view,
  ) {
    view.requestLayout(LayoutReason.childMounted);
  }

  @override
  void onDetach(Context context) {
    _operation++;
    _targetView = null;
    _controller = null;
    super.onDetach(context);
  }
}
