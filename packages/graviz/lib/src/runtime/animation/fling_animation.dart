import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';

class FlingAnimNode extends BaseAnimNode {
  final Fun3<double, double, bool> onUpdate;

  /// 惯性摩擦值（越大越快停）
  final double friction;

  /// 可选边界
  final double? min;
  final double? max;

  Simulation? _sim;
  double _offset;

  FlingAnimNode({
    required this.onUpdate,
    this.friction = 0.015,
    this.min,
    this.max,
    double initialOffset = 0,
    super.onStop,
    super.key,
    super.listeners,
  }) : _offset = initialOffset;

  double get offset => _offset;

  void jumpTo(double newOffset) {
    final old = _offset;
    _offset = _clamp(newOffset);
    onUpdate(_offset, _offset - old);
  }

  void fling(AnimScheduler am, double velocity) {
    _sim = ClampingScrollSimulation(position: _offset, velocity: velocity, friction: friction);
    reset();
    am.addAnimation(this);
  }

  double _clamp(double input) {
    final lo = min;
    final hi = max;
    if (lo == null || hi == null) return input;
    return input.clamp(lo, hi);
  }

  @override
  AnimFrameResult onFrame(int beginMicros, int nowMicros, int deltaMicros) {
    final sim = _sim;
    if (sim == null) {
      return AnimFrameResult.completed;
    }
    final t = (nowMicros - beginMicros) / 1000000.0;
    final next = _clamp(sim.x(t));
    final old = _offset;
    _offset = next;
    final continueRun = onUpdate(_offset, _offset - old);
    final simDone = sim.isDone(t);
    if (simDone || !continueRun) {
      return AnimFrameResult.completed;
    }

    return next != old ? AnimFrameResult.repaint : AnimFrameResult.continueTick;
  }

  @override
  void stop() {
    _sim = null;
    super.stop();
  }
}

mixin FlingAnimMixin on ContextProvider {
  final Set<FlingAnimNode> _flingSimulations = {};
  late final _flingListener = AnimNodeListener.of(onComplete: _onFlingComplete);

  void stopAllFling() {
    if (_flingSimulations.isEmpty) {
      return;
    }
    final simulations = _flingSimulations.toList(growable: false);
    _flingSimulations.clear();
    for (final simulation in simulations) {
      context.animScheduler.removeAnimation(simulation);
    }
  }

  FlingAnimNode startFling(double speed, bool Function(double offset, double diff) update) {
    final simulation = FlingAnimNode(onUpdate: update, listeners: [_flingListener]);
    _flingSimulations.add(simulation);
    simulation.fling(context.animScheduler, speed);
    return simulation;
  }

  void stopFling(FlingAnimNode node) {
    if (!_flingSimulations.remove(node)) {
      return;
    }
    context.animScheduler.removeAnimation(node);
  }

  void _onFlingComplete(AnimNode node) {
    _flingSimulations.remove(node);
  }

  @override
  @mustCallSuper
  void dispose() {
    stopAllFling();
    super.dispose();
  }
}
