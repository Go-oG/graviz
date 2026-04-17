import 'package:flutter/animation.dart';
import 'package:graviz/graviz.dart' hide Curve;

class AnimData {
  final AnimationTransform animation;
  final Duration duration;
  final Duration delay;
  final Curve curve;
  final int threshold;
  final int fps;
  final double speed;
  const AnimData({
    required this.animation,
    this.duration = const Duration(milliseconds: 500),
    this.delay = Duration.zero,
    this.curve = Curves.linear,
    this.threshold = 200,
    this.speed = 1,
    this.fps = 0,
  });

  Duration get totalDuration => delay + duration;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is AnimData &&
            runtimeType == other.runtimeType &&
            animation == other.animation &&
            duration == other.duration &&
            delay == other.delay &&
            curve == other.curve &&
            threshold == other.threshold &&
            fps == other.fps &&
            speed.equal(other.speed);
  }

  @override
  int get hashCode {
    return Object.hash(runtimeType, animation, duration, delay, curve, threshold, fps, speed);
  }
}

class AnimationSpec {
  static const none = AnimationSpec(enter: null, exit: null, update: null);
  final AnimData? enter;
  final AnimData? update;
  final AnimData? exit;
  final AnimationBehavior behavior;

  const AnimationSpec({
    this.enter = const AnimData(animation: ScaleInYAnimation(), duration: Duration(milliseconds: 1200)),
    this.exit = const AnimData(animation: ScaleOutYAnimation(), duration: Duration(milliseconds: 800)),
    this.update = const AnimData(animation: MorphAnimation(), duration: Duration(milliseconds: 800)),
    this.behavior = AnimationBehavior.normal,
  });

  bool check(DiffType type, [int count = -1]) {
    final spec = specOf(type);
    if (spec == null) {
      return false;
    }
    final threshold = spec.threshold;
    if (count > 0 && count > threshold && threshold > 0) {
      return false;
    }
    return true;
  }

  AnimData? specOf(DiffType type) {
    if (type == DiffType.add) {
      return enter;
    }
    if (type == DiffType.update) {
      return update;
    }
    return exit;
  }

  Duration durationOf(DiffType type) {
    return specOf(type)?.duration ?? Duration.zero;
  }

  Duration delayOf(DiffType type) {
    return specOf(type)?.delay ?? Duration.zero;
  }

  Curve curveOf(DiffType type) {
    return specOf(type)?.curve ?? Curves.linear;
  }

  AnimationTransform transformOf(DiffType type) {
    return specOf(type)?.animation ?? const MorphAnimation();
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is AnimationSpec &&
            runtimeType == other.runtimeType &&
            enter == other.enter &&
            update == other.update &&
            exit == other.exit &&
            behavior == other.behavior;
  }

  @override
  int get hashCode => Object.hash(runtimeType, enter, update, exit, behavior);
}
