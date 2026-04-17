import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

class TweenAnimNode<T> extends BaseAnimNode with ValuesObsProxyMixin<T> {
  final AnimData spec;
  final T from;
  final T to;
  late final DynamicTween<T> _tween;
  late ValueObs<T> _value;

  TweenAnimNode({required this.from, required this.to, required this.spec, super.key, super.listeners, super.onStop}) {
    _tween = DynamicTween(from, to);
    _value = ValueObs(from);
  }

  void setProgress(double t) => _value.value = _getValue(t);

  T _getValue(double t) {
    if (from == to) return to;
    return _tween.transform(t);
  }

  @override
  AnimFrameResult onFrame(int beginMicros, int nowMicros, int deltaMicros) {
    final durationMicros = spec.duration.inMicroseconds;
    if (durationMicros <= 0) {
      setProgress(1.0);
      return AnimFrameResult.completed;
    }

    final total = (durationMicros / (spec.speed <= 0 ? 1.0 : spec.speed)).clamp(1.0, double.infinity);
    final elapsed = (nowMicros - beginMicros);
    final raw = (elapsed / total).clamp(0.0, 1.0);
    final t = spec.curve.transform(raw);
    setProgress(t);
    if (raw >= 1.0) {
      return AnimFrameResult.completed;
    }
    return AnimFrameResult.repaint;
  }

  @override
  ValueObs<T> get valueObs => _value;

  @override
  int get delayMicros => spec.delay.inMicroseconds;

  @override
  int get fps => spec.fps;
}

class DiffAnimaNode extends BaseAnimNode {
  final DiffType type;
  final AnimData spec;

  void Function(double t)? _onProgress;
  List<void Function(double t)>? _progressListeners;
  double _progress = 0.0;
  bool _hasEmitted = false;
  bool _completedNormally = false;

  DiffAnimaNode(
    this.type, {
    required this.spec,
    void Function(double t)? onProgress,
    super.key,
    super.listeners,
    super.onStop,
  }) : _onProgress = onProgress;

  double get value => _progress;

  /// 是否正常推进到终点完成（与 `stop()` 或提前 `dispose()` 中断区分）
  bool get isCompletedNormally => _completedNormally;

  void addListener(void Function(double t) listener) {
    (_progressListeners ??= <void Function(double t)>[]).add(listener);
  }

  void removeListener(void Function(double t) listener) {
    _progressListeners?.remove(listener);
  }

  void _emitProgress(double t, {bool forceNotify = false}) {
    final changed = !_hasEmitted || _progress != t;
    _progress = t;
    _hasEmitted = true;
    if (!changed && !forceNotify) {
      return;
    }
    _onProgress?.call(t);
    final listeners = _progressListeners;
    if (listeners != null && listeners.isNotEmpty) {
      for (var i = 0; i < listeners.length; i++) {
        listeners[i](t);
      }
    }
  }

  @override
  AnimFrameResult onFrame(int beginMicros, int nowMicros, int deltaMicros) {
    final durationMicros = spec.duration.inMicroseconds;
    if (durationMicros <= 0) {
      _completedNormally = true;
      _emitProgress(spec.curve.transform(1.0), forceNotify: !_hasEmitted);
      return AnimFrameResult.completed;
    }

    final total = (durationMicros / (spec.speed <= 0 ? 1.0 : spec.speed)).clamp(1.0, double.infinity);
    final elapsed = nowMicros - beginMicros;
    final raw = (elapsed / total).clamp(0.0, 1.0);
    final t = spec.curve.transform(raw);
    if (raw >= 1.0) {
      _completedNormally = true;
      _emitProgress(t, forceNotify: !_hasEmitted);
      return AnimFrameResult.completed;
    }
    _emitProgress(t, forceNotify: !_hasEmitted);
    return AnimFrameResult.repaint;
  }

  @override
  int get delayMicros => spec.delay.inMicroseconds;

  @override
  int get fps => spec.fps;

  @override
  void reset() {
    _progress = 0.0;
    _hasEmitted = false;
    _completedNormally = false;
    super.reset();
  }

  @override
  void dispose() {
    super.dispose();
    _onProgress = null;
    _progressListeners?.clear();
  }
}

class ShapeTweenNode<T> extends BaseAnimNode {
  final AnimData spec;
  final Shape from;
  final Shape to;

  late final AnimFrame<T> _frame;

  ShapeTweenNode({
    required this.from,
    required this.to,
    required this.spec,
    required bool coordTransposed,
    super.key,
    super.listeners,
    super.onStop,
  }) {
    final tx = spec.animation as AnimationTransform<T>;
    _frame = tx.createAnimaFrame(coordTransposed, spec, from, to);
  }

  void _apply(double t) => (spec.animation as AnimationTransform<T>).applyAnim(_frame, t);

  @override
  AnimFrameResult onFrame(int beginMicros, int nowMicros, int deltaMicros) {
    final durationMicros = spec.duration.inMicroseconds;
    if (durationMicros <= 0) {
      _apply(1);
      return AnimFrameResult.completed;
    }

    final total = (durationMicros / (spec.speed <= 0 ? 1.0 : spec.speed)).clamp(1.0, double.infinity);
    final elapsed = (nowMicros - beginMicros).toDouble();
    final raw = (elapsed / total).clamp(0.0, 1.0);
    _apply(spec.curve.transform(raw));
    if (raw >= 1.0) {
      return AnimFrameResult.completed;
    }
    return AnimFrameResult.repaint;
  }

  @override
  int get delayMicros => spec.delay.inMicroseconds;

  @override
  int get fps => spec.fps;
}

class DynamicTween<T> extends Animatable<T> implements Disposable {
  final T begin;
  final T end;

  DynamicTween(this.begin, this.end);

  @protected
  T lerp(double t) {
    // Web 中整数值的 double 也会通过 is int 检查，需按泛型选择浮点插值
    if (T == double || T == num) {
      return lerpNum(begin as num, end as num, t) as T;
    }
    return lerpDynamic(begin, end, t) as T;
  }

  @override
  T transform(double t) {
    if (t == 0.0) {
      return begin;
    }
    if (t == 1.0) {
      return end;
    }
    return lerp(t);
  }

  @override
  String toString() => '$runtimeType($begin  $end)';

  @override
  void dispose() {}
}
