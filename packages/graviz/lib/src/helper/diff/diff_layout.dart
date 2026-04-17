import 'dart:async';

import 'package:graviz/graviz.dart';

import 'diff_anim_helper.dart';

final class DiffLayout<D extends MarkElement> {
  final MarkView view;
  final List<D> oldNodeList;
  final List<D> newNodeList;
  final FutureOr<void> Function(List<D>) onLayout;

  /// 第一个参数为动画进度
  /// 第二个参数为当前差异类型 [DiffType]
  /// 第三个参数为当前动画分组对应的节点
  /// 第四个参数为当前应参与渲染的所有节点（包含非动画节点，不含无退场动画的移除节点）
  final VoidFun4<double, DiffType, List<D>, List<D>> onAnimateFrameUpdate;

  final Fun2<DiffResult<D>, AnimationSpec?> optionFun;
  final Fun1<DiffResult<D>> onAnimateStart;
  final Fun1<DiffResult<D>> onAnimateEnd;
  final VoidFun1<Iterable<D>> removeDataCall;
  final int Function(DiffType type, List<D> nodes)? animateCountFun;

  /// 布局等待期间视图可能已经开启新一轮布局；返回 false 时丢弃本轮后续处理
  final bool Function()? isActive;

  /// ======== 布局 / 动画运行期状态 ========
  late final DiffResult<D> diffResult;
  late final AnimationSpec? option;

  Map<D, _UpdateStartSnap>? _updateStartSnaps;
  final List<(D, Shape)> _retainedStartShapes = [];
  List<D> _activeRenderNodes = const [];

  bool _didLayout = false;
  bool _canceled = false;
  bool _didCallAnimateStart = false;
  bool _didCallAnimateEnd = false;

  DiffLayout({
    required this.view,
    required this.oldNodeList,
    required this.newNodeList,
    required this.onLayout,
    required this.onAnimateFrameUpdate,
    required this.removeDataCall,
    required this.optionFun,
    required this.onAnimateStart,
    required this.onAnimateEnd,
    this.animateCountFun,
    this.isActive,
  }) {
    diffResult = Diff.diffData(oldNodeList, newNodeList);
    option = optionFun.call(diffResult);
  }

  /// 当前动画轮次实际参与渲染的活跃节点集合（仅包含新节点与参与退场动画的旧节点）
  List<D> get activeNodes => _activeRenderNodes;

  bool get _active => !_canceled && (isActive?.call() ?? true);

  /// 显式取消本轮差异布局或动画，立即释放所有暂留图形并阻止后续回调
  void cancel() {
    if (_canceled) {
      return;
    }
    _canceled = true;
    _releaseAllRetainedShapes();
    _updateStartSnaps = null;
  }

  FutureOr<List<AnimNode>> layout() {
    if (_didLayout) {
      throw StateError('DiffLayout.layout() can only be called once.');
    }
    _didLayout = true;
    if (!_active) {
      return const [];
    }

    if (oldNodeList.isEmpty && newNodeList.isEmpty) {
      final result = onLayout.call(newNodeList);
      if (result is Future<void>) {
        return result.then((_) => _finishEmptyLayout());
      }
      return _finishEmptyLayout();
    }

    _trackStartShapes();

    /// 只对 add/update 节点做当前轮布局
    final List<D> newLayoutNodes = <D>[...diffResult.addSet, ...diffResult.newUpdateSet];
    FutureOr<void> layoutResult;
    try {
      layoutResult = onLayout.call(newLayoutNodes);
    } catch (_) {
      _releaseAllRetainedShapes();
      _updateStartSnaps = null;
      rethrow;
    }

    if (layoutResult is Future<void>) {
      return layoutResult.then(
        (_) => _finishLayout(),
        onError: (Object error, StackTrace stackTrace) {
          _releaseAllRetainedShapes();
          _updateStartSnaps = null;
          Error.throwWithStackTrace(error, stackTrace);
        },
      );
    }
    return _finishLayout();
  }

  List<AnimNode> _finishEmptyLayout() {
    if (!_active) {
      return const [];
    }
    _activeRenderNodes = const [];
    _callAnimationEnd();
    return const [];
  }

  List<AnimNode> _finishLayout() {
    try {
      if (!_active) {
        _releaseAllRetainedShapes();
        return const [];
      }

      final frameData = _buildNodeFrame();
      _releaseUnusedRetainedShapes(frameData.updateFrames);
      _restoreShapes(frameData);

      final animNodeList = _createAnimNodes(frameData);
      if (animNodeList.isEmpty) {
        _callAnimationEnd();
        return const [];
      }
      return animNodeList;
    } catch (_) {
      _releaseAllRetainedShapes();
      rethrow;
    } finally {
      _updateStartSnaps = null;
    }
  }

  void _trackStartShapes() {
    final newUpdates = diffResult.newUpdateSet;
    if (newUpdates.isEmpty) {
      return;
    }

    final updateCount = animateCountFun?.call(DiffType.update, newUpdates) ?? newUpdates.length;
    Map<D, D>? oldUpdateNodeMap;
    Map<D, _UpdateStartSnap>? snaps;

    for (final node in newUpdates) {
      final spec = node.animSpecOf(option, DiffType.update);
      if (!shouldAnimateSpec(spec, updateCount, skipNoAnimation: true)) {
        continue;
      }
      oldUpdateNodeMap ??= <D, D>{for (final old in diffResult.oldUpdateSet) old: old};
      final oldNode = oldUpdateNodeMap[node];
      final startShape = oldNode?.shape ?? node.shape;
      final startStyle = oldNode?.style ?? node.style;
      (snaps ??= Map<D, _UpdateStartSnap>.identity())[node] = _UpdateStartSnap(
        shape: startShape,
        style: startStyle,
        spec: spec!,
      );
      // 复用节点在 onLayout 重建 shape 时会替换原图形，按当前 DiffLayout 任务暂留以避免动画开始前被 dispose
      if (startShape is! EmptyShape && (oldNode == null || identical(oldNode, node))) {
        node.retainTransitionShape(this, startShape);
        _retainedStartShapes.add((node, startShape));
      }
    }
    _updateStartSnaps = snaps;
  }

  void _releaseAllRetainedShapes() {
    if (_retainedStartShapes.isEmpty) {
      return;
    }
    for (final (node, shape) in _retainedStartShapes) {
      node.releaseTransitionShape(this, shape);
    }
    _retainedStartShapes.clear();
  }

  void _releaseUnusedRetainedShapes(List<(D, AnimFrame)> updateFrames) {
    if (_retainedStartShapes.isEmpty) {
      return;
    }
    if (updateFrames.isEmpty) {
      _releaseAllRetainedShapes();
      return;
    }
    final animatedNodes = Set<D>.identity();
    for (final (node, _) in updateFrames) {
      animatedNodes.add(node);
    }
    var writeIndex = 0;
    for (var i = 0; i < _retainedStartShapes.length; i++) {
      final entry = _retainedStartShapes[i];
      if (animatedNodes.contains(entry.$1)) {
        _retainedStartShapes[writeIndex++] = entry;
      } else {
        entry.$1.releaseTransitionShape(this, entry.$2);
      }
    }
    _retainedStartShapes.length = writeIndex;
  }

  _NodeFrame<D> _buildNodeFrame() {
    bool? coordTransposed;
    bool isCoordTransposed() => coordTransposed ??= view.coord.coord.isTransposed;

    final addFrames = _buildSimpleFrames(diffResult.addSet, DiffType.add, isCoordTransposed);
    final updateFrames = _buildUpdateFrames(isCoordTransposed);
    final removeFrames = _buildSimpleFrames(diffResult.removeSet, DiffType.remove, isCoordTransposed);

    return _NodeFrame<D>(
      addFrames: addFrames,
      updateFrames: updateFrames,
      removeFrames: removeFrames,
    );
  }

  List<(D, AnimFrame)> _buildSimpleFrames(
    List<D> nodes,
    DiffType type,
    bool Function() isCoordTransposed,
  ) {
    if (nodes.isEmpty) {
      return const [];
    }
    final count = animateCountFun?.call(type, nodes) ?? nodes.length;
    List<(D, AnimFrame)>? result;

    for (final node in nodes) {
      final spec = node.animSpecOf(option, type);
      if (!shouldAnimateSpec(spec, count, skipNoAnimation: true)) {
        continue;
      }
      final endShape = node.shape;
      final beginShape = type == DiffType.add ? EmptyShape() : endShape;
      final style = node.style;
      final frame = spec!.animation
          .createAnimaFrame(isCoordTransposed(), spec, beginShape, endShape)
          .withStyles(style, style);
      (result ??= <(D, AnimFrame)>[]).add((node, frame));
    }

    return result ?? const [];
  }

  List<(D, AnimFrame)> _buildUpdateFrames(bool Function() isCoordTransposed) {
    final snaps = _updateStartSnaps;
    if (snaps == null || snaps.isEmpty) {
      return const [];
    }
    List<(D, AnimFrame)>? result;

    for (final entry in snaps.entries) {
      final node = entry.key;
      final snap = entry.value;
      final beginShape = snap.shape;
      final endShape = node.shape;
      final beginStyle = snap.style;
      final endStyle = node.style;
      final spec = snap.spec;

      if (spec.animation is MorphAnimation && identical(beginShape, endShape) && beginStyle == endStyle) {
        continue;
      }
      final frame = spec.animation
          .createAnimaFrame(isCoordTransposed(), spec, beginShape, endShape)
          .withStyles(beginStyle, endStyle);
      (result ??= <(D, AnimFrame)>[]).add((node, frame));
    }

    return result ?? const [];
  }

  void _restoreShapes(_NodeFrame<D> frameData) {
    for (final (node, frame) in frameData.addFrames) {
      node.shape = frame.endShape;
    }
    for (final (node, frame) in frameData.updateFrames) {
      node.shape = frame.endShape;
    }
    for (final (node, frame) in frameData.removeFrames) {
      node.shape = frame.endShape;
    }
  }

  List<DiffAnimaNode> _createAnimNodes(_NodeFrame<D> frameData) {
    final hasRemoves = frameData.removeFrames.isNotEmpty;
    final List<D> allNodeList = hasRemoves
        ? <D>[...diffResult.newSet, for (final (node, _) in frameData.removeFrames) node]
        : List<D>.from(diffResult.newSet);
    _activeRenderNodes = allNodeList;

    if (frameData.addFrames.isEmpty && !hasRemoves && frameData.updateFrames.isEmpty) {
      return const [];
    }

    final coordinator = DiffAnimCoordinator(
      isActive: () => _active,
      onStart: _callAnimationStart,
      onEnd: _callAnimationEnd,
      onCancel: cancel,
      onAllRemovesComplete: hasRemoves
          ? () {
              allNodeList
                ..clear()
                ..addAll(diffResult.newSet);
            }
          : null,
    );

    final List<DiffAnimaNode> result = [];
    result.addAll(
      buildDiffAnimNodes<D, AnimFrame>(
        entries: frameData.addFrames,
        diffType: DiffType.add,
        allNodes: allNodeList,
        specOf: (frame) => frame.spec,
        applyFrame: _applyAnimFrame,
        onFrameUpdate: onAnimateFrameUpdate,
        coordinator: coordinator,
      ),
    );
    result.addAll(
      buildDiffAnimNodes<D, AnimFrame>(
        entries: frameData.removeFrames,
        diffType: DiffType.remove,
        allNodes: allNodeList,
        specOf: (frame) => frame.spec,
        applyFrame: _applyAnimFrame,
        onFrameUpdate: onAnimateFrameUpdate,
        coordinator: coordinator,
      ),
    );
    result.addAll(
      buildDiffAnimNodes<D, AnimFrame>(
        entries: frameData.updateFrames,
        diffType: DiffType.update,
        allNodes: allNodeList,
        specOf: (frame) => frame.spec,
        applyFrame: _applyAnimFrame,
        onFrameUpdate: onAnimateFrameUpdate,
        coordinator: coordinator,
      ),
    );
    return result;
  }

  static void _applyAnimFrame(AnimFrame frame, double t) {
    frame.spec.animation.applyAnim(frame, t);
  }

  void _callAnimationStart() {
    if (_didCallAnimateStart || !_active) {
      return;
    }
    _didCallAnimateStart = true;
    onAnimateStart.call(diffResult);
  }

  void _callAnimationEnd() {
    if (_didCallAnimateEnd) {
      return;
    }
    _didCallAnimateEnd = true;
    _releaseAllRetainedShapes();
    if (!_active) {
      return;
    }

    onAnimateEnd.call(diffResult);
    removeDataCall.call(_disposedNodesOnEnd());
  }

  Iterable<D> _disposedNodesOnEnd() sync* {
    yield* diffResult.removeSet;
    if (diffResult.oldUpdateSet.isEmpty) {
      return;
    }
    final newUpdateIdentitySet = Set<D>.identity()..addAll(diffResult.newUpdateSet);
    for (final oldNode in diffResult.oldUpdateSet) {
      if (!newUpdateIdentitySet.contains(oldNode)) {
        yield oldNode;
      }
    }
  }
}

final class _UpdateStartSnap {
  final Shape shape;
  final PaintStyle style;
  final AnimData spec;

  const _UpdateStartSnap({
    required this.shape,
    required this.style,
    required this.spec,
  });
}

final class _NodeFrame<D> {
  final List<(D, AnimFrame)> addFrames;
  final List<(D, AnimFrame)> updateFrames;
  final List<(D, AnimFrame)> removeFrames;

  const _NodeFrame({
    required this.addFrames,
    required this.updateFrames,
    required this.removeFrames,
  });
}
