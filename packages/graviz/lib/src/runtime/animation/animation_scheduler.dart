import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';

///==================动画调度========================

abstract interface class AnimScheduler {
  void addAnimation(AnimNode animation);

  void addAnimations(Iterable<AnimNode> animations);

  void removeAnimation(AnimNode animation);

  void removeAnimations(Iterable<AnimNode> animations);

  void clearAnimation();

  void disposeAnimations(List<Object> keys);
}

/// 可挂起节点而不销毁其时间轴和监听器
abstract interface class SuspendableAnimScheduler implements AnimScheduler {
  void suspendAnimation(AnimNode animation);

  void resumeAnimation(AnimNode animation);
}

mixin AnimSchedulerHostMixin on RenderBox implements SuspendableAnimScheduler {
  late final _rootListener = AnimNodeListener.of(onComplete: (n) => n.finished = true);

  List<AnimNode> _pendingNodes = [];
  List<AnimNode> _activeNodes = [];

  bool _isIterating = false;
  final Set<AnimNode> _removeNodesOnEach = {};
  final Set<AnimNode> _suspendedNodes = Set.identity();

  int _nowMicros = 0;
  int _tickerEpochMicros = 0;

  int get nowMicros => _nowMicros;

  bool get hasActiveNodes => _activeNodes.isNotEmpty || _pendingNodes.isNotEmpty;

  bool get hasRunnableNodes =>
      _activeNodes.any((node) => !node.isFinished && !_suspendedNodes.contains(node)) ||
      _pendingNodes.any((node) => !node.isFinished && !_suspendedNodes.contains(node));

  Ticker? _ticker;

  Ticker get ticker {
    final tt = _ticker;
    if (tt != null) {
      return tt;
    }
    return _ticker = getTickerProvider().createTicker(_onTick);
  }

  void disposeTicker() {
    _ticker?.dispose();
    _ticker = null;
  }

  @protected
  void resumeTickerIfNeeded() {
    _launchTicker();
  }

  TickerProvider getTickerProvider();

  void _onTick(Duration frameTime) {
    _nowMicros = _tickerEpochMicros + frameTime.inMicroseconds;
    if (_pendingNodes.isNotEmpty) {
      _activeNodes.addAll(_pendingNodes);
      _pendingNodes.clear();
    }

    _isIterating = true;

    bool hasChange = false;

    for (int i = 0; i < _activeNodes.length; i++) {
      final node = _activeNodes[i];
      if (_removeNodesOnEach.contains(node) || _suspendedNodes.contains(node)) continue;

      try {
        if (node.advanceFrame(_nowMicros)) {
          hasChange = true;
        }
      } catch (e, stack) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: e,
            stack: stack,
            library: 'ChartAnimScheduler',
            context: ErrorDescription('while advancing animation frame'),
          ),
        );
        // 出错的节点强制标记为完成
        node.finished = true;
      }
    }
    _isIterating = false;

    for (int i = _activeNodes.length - 1; i >= 0; i--) {
      final n = _activeNodes[i];
      if (n.isFinished || _removeNodesOnEach.contains(n)) {
        _activeNodes.removeAt(i);
        _suspendedNodes.remove(n);
        n.dispose();
        onAnimNodeRemoved(n);
      }
    }
    _removeNodesOnEach.clear();

    if (hasChange) {
      onShouldCallRepaint();
    }

    if (!hasRunnableNodes) {
      disposeTicker();
    }
  }

  @protected
  bool get canLaunchTicker => true;

  void _launchTicker() {
    if (!canLaunchTicker || !hasRunnableNodes) {
      return;
    }
    final ticker = this.ticker;
    if (!ticker.isActive) {
      _tickerEpochMicros = _nowMicros;
      unawaited(ticker.start());
    }
  }

  @override
  void dispose() {
    clearAnimation();
    disposeTicker();
    super.dispose();
  }

  @override
  void addAnimation(AnimNode animation) {
    _addInner(animation);
    _launchTicker();
    onShouldCallRepaint();
  }

  @override
  void addAnimations(Iterable<AnimNode> animations) {
    for (var item in animations) {
      _addInner(item);
    }
    _launchTicker();
    onShouldCallRepaint();
  }

  void _addInner(AnimNode node) {
    _pendingNodes.add(node);
    node.addAnimListener(_rootListener);
    onAnimNodeAdded(node);
  }

  @override
  void removeAnimation(AnimNode animation) {
    _suspendedNodes.remove(animation);
    final removedPending = _pendingNodes.remove(animation);
    if (_isIterating) {
      if (_activeNodes.contains(animation)) {
        _removeNodesOnEach.add(animation);
        animation.stop();
      } else if (removedPending) {
        animation.dispose();
        onAnimNodeRemoved(animation);
      }
    } else {
      final removedRunning = _activeNodes.remove(animation);
      if (removedPending || removedRunning) {
        animation.dispose();
        onAnimNodeRemoved(animation);
      }
    }
    if (!hasRunnableNodes && !_isIterating) {
      disposeTicker();
    }
  }

  @override
  void removeAnimations(Iterable<AnimNode> animations) {
    for (var item in animations) {
      removeAnimation(item);
    }
  }

  @override
  void disposeAnimations(List<Object> key) {
    final keySet = key.toSet();
    _pendingNodes.removeWhere((e) {
      if (keySet.contains(e.key)) {
        _suspendedNodes.remove(e);
        e.dispose();
        onAnimNodeRemoved(e);
        return true;
      }
      return false;
    });

    if (!_isIterating) {
      _activeNodes.removeWhere((e) {
        if (keySet.contains(e.key)) {
          _suspendedNodes.remove(e);
          e.dispose();
          onAnimNodeRemoved(e);
          return true;
        }
        return false;
      });
      if (!hasRunnableNodes) disposeTicker();
    } else {
      for (var node in _activeNodes) {
        if (keySet.contains(node.key)) {
          removeAnimation(node);
        }
      }
    }
  }

  @override
  void clearAnimation() {
    _suspendedNodes.clear();
    final oldList = _pendingNodes;
    _pendingNodes = [];
    for (var a in oldList) {
      a.dispose();
      onAnimNodeRemoved(a);
    }

    final oldRuningList = _activeNodes;
    _activeNodes = [];
    for (var a in oldRuningList) {
      a.dispose();
      onAnimNodeRemoved(a);
    }
    _removeNodesOnEach.clear();
    disposeTicker();
  }

  @override
  void suspendAnimation(AnimNode animation) {
    if (!_activeNodes.contains(animation) && !_pendingNodes.contains(animation)) return;
    _suspendedNodes.add(animation);
    if (!_isIterating && !hasRunnableNodes) disposeTicker();
  }

  @override
  void resumeAnimation(AnimNode animation) {
    if (_suspendedNodes.remove(animation)) {
      _launchTicker();
      onShouldCallRepaint();
    }
  }

  void onAnimNodeAdded(AnimNode animation) {}

  void onAnimNodeRemoved(AnimNode animation) {}

  void onShouldCallRepaint();
}

mixin AnimSchedulerProxyMixin on RenderNode implements AnimScheduler {
  AnimScheduler get animScheduler;

  @override
  void addAnimation(AnimNode animation) => animScheduler.addAnimation(animation);

  @override
  void addAnimations(Iterable<AnimNode> animations) => animScheduler.addAnimations(animations);

  @override
  void removeAnimation(AnimNode animation) => animScheduler.removeAnimation(animation);

  @override
  void removeAnimations(Iterable<AnimNode> animations) => animScheduler.removeAnimations(animations);

  @override
  void clearAnimation() => animScheduler.clearAnimation();

  @override
  void disposeAnimations(List<Object> keys) => animScheduler.disposeAnimations(keys);
}
