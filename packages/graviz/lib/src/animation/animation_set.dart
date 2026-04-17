import 'dart:collection';

import 'package:graviz/graviz.dart';

/// 用于实现多个动画的组合执行（类似 Android AnimatorSet）
///
/// [AnimationSet] 本身作为一个顶层 [AnimNode] 交给调度器驱动，内部动画不会再
/// 单独加入调度器
/// 集合总时长由内部动画和依赖关系共同决定
/// 外层仅负责统一延迟和帧率控制
class AnimationSet extends BaseAnimNode {
  AnimationSet({
    Duration delay = Duration.zero,
    int fps = 0,
    super.key,
    super.listeners,
    super.onStop,
  }) : _delayMicros = delay.inMicroseconds,
       _fps = fps;

  final int _delayMicros;
  final int _fps;

  final Map<AnimNode, _Node> _mNodeMap = {};
  final List<_Node> _mNodes = [];
  final List<_Group> _groups = [];
  final List<_Group> _rootGroups = [];
  final List<_Group> _activeGroups = [];

  _Node? _currentNode;
  bool _compiled = false;
  bool _started = false;

  /// 设置一个动画作为当前构建位置
  /// 如果已经存在当前动画，则新动画会与当前动画同时执行
  AnimationSet play(AnimNode anim) {
    _ensureCanModify();
    final node = _getNodeForAnimation(anim);
    if (_currentNode == null) {
      _currentNode = node;
    } else {
      _currentNode!.addSibling(node);
    }
    _markDirty();
    return this;
  }

  /// 顺序执行：A -> B -> C
  AnimationSet playSequentially(List<AnimNode> items) {
    if (items.isEmpty) return this;
    _ensureCanModify();
    _Node? last;
    for (final item in items) {
      final node = _getNodeForAnimation(item);
      if (last != null) {
        last.addChild(node);
      }
      last = node;
    }
    _currentNode = last;
    _markDirty();
    return this;
  }

  /// 与当前动画同时执行
  AnimationSet playWith(Iterable<AnimNode> items) {
    _ensureCanModify();
    for (final item in items) {
      final node = _getNodeForAnimation(item);
      if (_currentNode == null) {
        _currentNode = node;
      } else {
        _currentNode!.addSibling(node);
      }
    }
    _markDirty();
    return this;
  }

  /// 在当前动画之前执行
  AnimationSet before(AnimNode anim) {
    _ensureCanModify();
    final node = _getNodeForAnimation(anim);
    _currentNode?.addParent(node);
    _markDirty();
    return this;
  }

  /// 在当前动画之后执行
  AnimationSet after(AnimNode anim) {
    _ensureCanModify();
    final node = _getNodeForAnimation(anim);
    _currentNode?.addChild(node);
    _markDirty();
    return this;
  }

  _Node _getNodeForAnimation(AnimNode anim) {
    return _mNodeMap.putIfAbsent(anim, () {
      final node = _Node(anim);
      _mNodes.add(node);
      return node;
    });
  }

  void _markDirty() {
    _compiled = false;
  }

  void _ensureCanModify() {
    if (_started || isRunning) {
      throw StateError('AnimationSet cannot be modified after it has started. Call reset() before rebuilding it.');
    }
  }

  @override
  int get delayMicros => _delayMicros;

  @override
  int get fps => _fps;

  @override
  AnimFrameResult onFrame(int beginMicros, int nowMicros, int deltaMicros) {
    if (!_compiled) {
      _compileGraph();
    }
    if (_groups.isEmpty) {
      return AnimFrameResult.completedNoRepaint;
    }
    if (!_started) {
      _started = true;
      for (final group in _groups) {
        group.resetRuntime();
      }
      for (final group in _rootGroups) {
        _startGroup(group);
      }
    }

    var needsRepaint = false;
    var i = 0;
    while (i < _activeGroups.length) {
      final group = _activeGroups[i];
      if (!group.active) {
        _activeGroups.removeAt(i);
        continue;
      }
      needsRepaint = group.advanceFrame(nowMicros) || needsRepaint;
      if (!group.isComplete) {
        i++;
        continue;
      }

      group.active = false;
      _activeGroups.removeAt(i);

      for (final child in group.children) {
        child.remainingParents--;
        if (child.remainingParents == 0) {
          _startGroup(child);
        }
      }
    }

    if (_activeGroups.isNotEmpty) {
      return needsRepaint ? AnimFrameResult.repaint : AnimFrameResult.continueTick;
    }
    return needsRepaint ? AnimFrameResult.completed : AnimFrameResult.completedNoRepaint;
  }

  void _startGroup(_Group group) {
    if (group.started) {
      return;
    }
    group.start();
    _activeGroups.add(group);
  }

  void _compileGraph() {
    _groups.clear();
    _rootGroups.clear();
    _activeGroups.clear();

    if (_mNodes.isEmpty) {
      _compiled = true;
      return;
    }

    final nodeGroupMap = <_Node, _Group>{};
    for (final node in _mNodes) {
      if (nodeGroupMap.containsKey(node)) {
        continue;
      }
      final group = _Group();
      final queue = Queue<_Node>()..add(node);
      nodeGroupMap[node] = group;

      while (queue.isNotEmpty) {
        final current = queue.removeFirst();
        group.nodes.add(current);
        for (final sibling in current.siblings) {
          if (nodeGroupMap.containsKey(sibling)) {
            continue;
          }
          nodeGroupMap[sibling] = group;
          queue.add(sibling);
        }
      }
      _groups.add(group);
    }

    for (final group in _groups) {
      for (final node in group.nodes) {
        for (final parent in node.parents) {
          final parentGroup = nodeGroupMap[parent]!;
          if (identical(parentGroup, group)) {
            throw StateError('AnimationSet cannot make the same animations both sequential and concurrent.');
          }
          group.parents.add(parentGroup);
          parentGroup.children.add(group);
        }
        for (final child in node.children) {
          final childGroup = nodeGroupMap[child]!;
          if (identical(childGroup, group)) {
            throw StateError('AnimationSet cannot make the same animations both sequential and concurrent.');
          }
          group.children.add(childGroup);
          childGroup.parents.add(group);
        }
      }
    }

    for (final group in _groups) {
      group.remainingParents = group.parents.length;
      if (group.parents.isEmpty) {
        _rootGroups.add(group);
      }
    }

    if (_hasDependencyCycle()) {
      throw StateError('AnimationSet contains a dependency cycle.');
    }

    _compiled = true;
  }

  bool _hasDependencyCycle() {
    if (_groups.isEmpty) {
      return false;
    }

    final queue = Queue<_Group>()..addAll(_rootGroups);
    final remainingParentMap = <_Group, int>{for (final group in _groups) group: group.parents.length};
    var visitedCount = 0;

    while (queue.isNotEmpty) {
      final group = queue.removeFirst();
      visitedCount++;
      for (final child in group.children) {
        final remaining = remainingParentMap[child]! - 1;
        remainingParentMap[child] = remaining;
        if (remaining == 0) {
          queue.add(child);
        }
      }
    }

    return visitedCount != _groups.length;
  }

  @override
  void reset() {
    super.reset();
    _started = false;
    _activeGroups.clear();
    for (final node in _mNodes) {
      node.resetAnimation();
    }
    for (final group in _groups) {
      group.resetRuntime();
    }
  }

  @override
  void stop([bool reset = true]) {
    for (final node in _mNodes) {
      if (!node.animate.isFinished) {
        node.animate.stop();
      }
      if (reset) {
        node.resetAnimation();
      }
    }
    _activeGroups.clear();
    _started = false;
    super.stop();
  }

  @override
  void dispose() {
    for (final node in _mNodes) {
      node.animate.dispose();
    }
    _activeGroups.clear();
    _groups.clear();
    _rootGroups.clear();
    super.dispose();
  }
}

class _Node {
  final AnimNode animate;

  final Set<_Node> parents = {};
  final Set<_Node> children = {};
  final Set<_Node> siblings = {};

  _Node(this.animate);

  void addChild(_Node node) {
    if (children.add(node)) {
      node.parents.add(this);
    }
  }

  void addSibling(_Node node) {
    if (identical(this, node)) {
      return;
    }
    if (siblings.add(node)) {
      node.siblings.add(this);
    }
  }

  void addParent(_Node node) {
    if (parents.add(node)) {
      node.children.add(this);
    }
  }

  void resetAnimation() {
    final anim = animate;
    if (anim is BaseAnimNode) {
      anim.reset();
    }
  }
}

class _Group {
  final Set<_Node> nodes = {};
  final Set<_Group> parents = {};
  final Set<_Group> children = {};

  int remainingParents = 0;
  bool started = false;
  bool active = false;

  bool get isComplete {
    for (final node in nodes) {
      if (!node.animate.isFinished) {
        return false;
      }
    }
    return true;
  }

  void resetRuntime() {
    remainingParents = parents.length;
    started = false;
    active = false;
  }

  void start() {
    started = true;
    active = true;
    for (final node in nodes) {
      node.resetAnimation();
    }
  }

  bool advanceFrame(int nowMicros) {
    var needsRepaint = false;
    for (final node in nodes) {
      final anim = node.animate;
      if (!anim.isFinished) {
        needsRepaint = anim.advanceFrame(nowMicros) || needsRepaint;
      }
    }
    return needsRepaint;
  }
}
