import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

abstract class AnimNode {
  Object? get key;

  bool get isFinished;

  set finished(bool v);

  int get startTimeMicros;

  set startTimeMicros(int v);

  ///每帧回调,如果发生了改变 需要重绘返回true
  bool advanceFrame(int nowMicros);

  void stop() {}

  void addAnimListener(AnimNodeListener listener);

  void dispose();

  bool get isCanceled;

  bool get isRunning;
}

final class AnimNodeListener {
  final void Function(AnimNode animation)? onBegin;
  final void Function(AnimNode animation)? onComplete;
  final int priority;

  const AnimNodeListener({this.onBegin, this.onComplete}) : priority = 0;

  const AnimNodeListener.of({this.onComplete}) : priority = 100, onBegin = null;
}

abstract class BaseAnimNode implements AnimNode {
  final List<AnimNodeListener> _listeners = [];

  @override
  final Object? key;
  final VoidCallback? onStop;

  @override
  int startTimeMicros = -1;

  bool _done = false;
  bool _cancelFlag = false;

  int _lastMicros = -1;
  bool _started = false;
  bool _ended = false;

  BaseAnimNode({this.onStop, this.key, List<AnimNodeListener>? listeners}) {
    if (listeners != null) {
      for (final l in listeners) {
        addAnimListener(l);
      }
    }
  }

  @override
  bool get isFinished => _done;

  @override
  set finished(bool v) => _done = v;

  @override
  void addAnimListener(AnimNodeListener listener) {
    int i = _listeners.indexWhere((e) => e.priority > listener.priority);
    if (i == -1) i = _listeners.length;
    _listeners.insert(i, listener);
  }

  /// 每帧回调：返回 true 表示需要重绘
  @nonVirtual
  @override
  bool advanceFrame(int nowMicros) {
    if (_done) return false;
    if (_cancelFlag) {
      _done = true;
      _finishOnce();
      return false;
    }
    if (startTimeMicros < 0) startTimeMicros = nowMicros;

    final beginMicros = startTimeMicros + delayMicros;
    if (nowMicros < beginMicros) return false;
    final int targetFps = fps;
    if (targetFps > 0 && _lastMicros >= 0) {
      final int intervalMicros = 1000000 ~/ targetFps;
      if (nowMicros - _lastMicros < intervalMicros) {
        return false;
      }
    }

    _notifyStartOnce();
    final last = _lastMicros;
    final delta = (last < 0) ? 0 : (nowMicros - last);
    _lastMicros = nowMicros;
    final res = onFrame(beginMicros, nowMicros, delta);
    if (!res.continueNextTick) {
      _done = true;
      _finishOnce();
    }
    return res.needsRepaint;
  }

  AnimFrameResult onFrame(int beginMicros, int nowMicros, int deltaMicros);

  @override
  void stop() {
    if (_done) return;
    _cancelFlag = true;
    _done = true;
    _finishOnce();
  }

  @mustCallSuper
  @override
  void dispose() {
    if (!_done) {
      _done = true;
    }
    _finishOnce();
    _listeners.clear();
  }

  @override
  bool get isCanceled => _cancelFlag;

  @override
  bool get isRunning => _started && !_done && !_cancelFlag;

  int get delayMicros => 0;

  //0或者负数表示不限制
  int get fps => -1;

  void reset() {
    startTimeMicros = -1;
    _done = false;
    _cancelFlag = false;
    _lastMicros = -1;
    _started = false;
    _ended = false;
  }

  void _notifyStartOnce() {
    if (_started) return;
    _started = true;
    for (final v in _listeners) {
      try {
        v.onBegin?.call(this);
      } catch (e, s) {
        logE('Animation onBegin listener error: $e', s);
      }
    }
  }

  void _notifyEndOnce() {
    if (_ended) return;
    _ended = true;
    for (final v in _listeners) {
      try {
        v.onComplete?.call(this);
      } catch (e, s) {
        logE('Animation onComplete listener error: $e', s);
      }
    }
  }

  void _finishOnce() {
    if (_ended) {
      onStop?.call();
      return;
    }
    _notifyEndOnce();
    onStop?.call();
  }
}

enum AnimFrameResult {
  repaint(true, true),
  continueTick(true, false),
  completed(false, true),
  completedNoRepaint(false, false);

  final bool continueNextTick;

  final bool needsRepaint;

  const AnimFrameResult(this.continueNextTick, this.needsRepaint);
}
