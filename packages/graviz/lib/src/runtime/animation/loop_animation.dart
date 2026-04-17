import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

enum LoopAnimMode { restart, reverse }

class LoopAnimNode extends BaseAnimNode {
  LoopAnimNode({
    required this.durationMicros,
    this.mode = LoopAnimMode.restart,
    this.onValue,
    this.initialValue = 0,
    this.fixedFps = -1,
    this.fixedDelayMicros = 0,
    super.onStop,
    super.key,
    super.listeners,
  }) : assert(durationMicros > 0, 'durationMicros must be > 0');

  /// 单轮时长，单位微秒
  final int durationMicros;
  final LoopAnimMode mode;
  final ValueChanged<double>? onValue;

  /// 初始值，仅在真正开始前有意义
  final double initialValue;
  final int fixedFps;
  final int fixedDelayMicros;

  double _value = 0;
  double _elapsedT = 0;

  double get value => _value;

  double get elapsedT => _elapsedT;

  @nonVirtual
  @override
  int get fps => fixedFps;

  @nonVirtual
  @override
  int get delayMicros => fixedDelayMicros;

  @override
  void reset() {
    super.reset();
    _value = initialValue;
    _elapsedT = initialValue;
  }

  @override
  AnimFrameResult onFrame(int beginMicros, int nowMicros, int deltaMicros) {
    final int elapsed = math.max(0, nowMicros - beginMicros);
    _elapsedT = math.max(0.0, elapsed / durationMicros);
    final int currentCycle = elapsed ~/ durationMicros;
    final int cycleElapsed = elapsed % durationMicros;
    final double t = (cycleElapsed / durationMicros).clamp(0, 1);

    switch (mode) {
      case LoopAnimMode.restart:
        _value = t;
        break;
      case LoopAnimMode.reverse:
        final forward = currentCycle.isEven;
        _value = forward ? t : (1.0 - t);
        break;
    }

    _value = _value.clamp(0.0, 1.0);
    onValue?.call(_value);
    return AnimFrameResult.repaint;
  }
}
