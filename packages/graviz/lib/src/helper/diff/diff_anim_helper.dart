import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

/// 校验当前动画配置是否应创建动画节点
bool shouldAnimateSpec(AnimData? spec, int count, {bool skipNoAnimation = false}) {
  if (spec == null) {
    return false;
  }
  if (skipNoAnimation && spec.animation is NoAnimation) {
    return false;
  }
  if (spec.delay <= Duration.zero && spec.duration <= Duration.zero) {
    return false;
  }
  if (spec.threshold > 0 && count > spec.threshold) {
    return false;
  }
  return true;
}

/// 统一管理多组差异动画的起止生命周期与退场切换计数
final class DiffAnimCoordinator {
  final bool Function() isActive;
  final VoidCallback onStart;
  final VoidCallback onEnd;
  final VoidCallback onCancel;
  final VoidCallback? onAllRemovesComplete;

  int _remainingTotal = 0;
  int _remainingRemove = 0;
  bool _didStart = false;
  bool _didEnd = false;
  bool _didCancel = false;

  DiffAnimCoordinator({
    required this.isActive,
    required this.onStart,
    required this.onEnd,
    required this.onCancel,
    this.onAllRemovesComplete,
  });

  void registerNode(DiffType type) {
    _remainingTotal++;
    if (type == DiffType.remove) {
      _remainingRemove++;
    }
  }

  void handleBegin() {
    if (_didStart || _didCancel || !isActive()) {
      return;
    }
    _didStart = true;
    onStart();
  }

  void handleComplete(DiffType type, {required bool completedNormally}) {
    if (!completedNormally || !isActive()) {
      handleCancel();
      return;
    }
    if (_didCancel || _didEnd) {
      return;
    }
    if (type == DiffType.remove && _remainingRemove > 0) {
      _remainingRemove--;
      if (_remainingRemove == 0) {
        onAllRemovesComplete?.call();
      }
    }
    if (_remainingTotal > 0) {
      _remainingTotal--;
      if (_remainingTotal == 0) {
        _didEnd = true;
        onEnd();
      }
    }
  }

  void handleCancel() {
    if (_didCancel || _didEnd) {
      return;
    }
    _didCancel = true;
    onCancel();
  }
}

/// 将同类型差异帧按 [AnimData] 合批为 [DiffAnimaNode]，并绑定统一生命周期与去重帧应用
List<DiffAnimaNode> buildDiffAnimNodes<N, F>({
  required List<(N node, F frame)> entries,
  required DiffType diffType,
  required List<N> allNodes,
  required AnimData Function(F frame) specOf,
  required void Function(F frame, double t) applyFrame,
  required VoidFun4<double, DiffType, List<N>, List<N>> onFrameUpdate,
  required DiffAnimCoordinator coordinator,
}) {
  if (entries.isEmpty) {
    return const [];
  }

  // 快路径：绝大多数场景下同组节点共用同一 AnimData，无需分配 HashMap
  final firstSpec = specOf(entries.first.$2);
  var singleSpec = true;
  for (var i = 1; i < entries.length; i++) {
    if (specOf(entries[i].$2) != firstSpec) {
      singleSpec = false;
      break;
    }
  }

  if (singleSpec) {
    final frames = <F>[for (final (_, frame) in entries) frame];
    final nodes = <N>[for (final (node, _) in entries) node];
    return [
      _createGroupNode(
        spec: firstSpec,
        diffType: diffType,
        animFrames: frames,
        animNodes: nodes,
        allNodes: allNodes,
        applyFrame: applyFrame,
        onFrameUpdate: onFrameUpdate,
        coordinator: coordinator,
      ),
    ];
  }

  final groupMap = <AnimData, _DiffAnimGroup<N, F>>{};
  for (final (node, frame) in entries) {
    final spec = specOf(frame);
    final group = groupMap.putIfAbsent(spec, _DiffAnimGroup<N, F>.new);
    group.nodes.add(node);
    group.frames.add(frame);
  }

  final result = <DiffAnimaNode>[];
  for (final entry in groupMap.entries) {
    result.add(
      _createGroupNode(
        spec: entry.key,
        diffType: diffType,
        animFrames: entry.value.frames,
        animNodes: entry.value.nodes,
        allNodes: allNodes,
        applyFrame: applyFrame,
        onFrameUpdate: onFrameUpdate,
        coordinator: coordinator,
      ),
    );
  }
  return result;
}

DiffAnimaNode _createGroupNode<N, F>({
  required AnimData spec,
  required DiffType diffType,
  required List<F> animFrames,
  required List<N> animNodes,
  required List<N> allNodes,
  required void Function(F frame, double t) applyFrame,
  required VoidFun4<double, DiffType, List<N>, List<N>> onFrameUpdate,
  required DiffAnimCoordinator coordinator,
}) {
  void applyAll(double t) {
    for (var i = 0; i < animFrames.length; i++) {
      applyFrame(animFrames[i], t);
    }
  }

  final initialT = spec.curve.transform(0.0);
  applyAll(initialT);
  var lastAppliedT = initialT;

  coordinator.registerNode(diffType);

  final animaNode = DiffAnimaNode(
    diffType,
    spec: spec,
    onProgress: (t) {
      if (!coordinator.isActive()) {
        return;
      }
      if (t != lastAppliedT) {
        applyAll(t);
        lastAppliedT = t;
      }
      onFrameUpdate(t, diffType, animNodes, allNodes);
    },
  );

  animaNode.addAnimListener(
    AnimNodeListener(
      onBegin: (_) => coordinator.handleBegin(),
      onComplete: (node) {
        final completedNormally = node is DiffAnimaNode ? node.isCompletedNormally : !node.isCanceled;
        if (completedNormally && coordinator.isActive() && lastAppliedT != 1.0) {
          applyAll(1.0);
          lastAppliedT = 1.0;
        }
        coordinator.handleComplete(diffType, completedNormally: completedNormally);
      },
    ),
  );

  return animaNode;
}

final class _DiffAnimGroup<N, F> {
  final List<N> nodes = [];
  final List<F> frames = [];
}
