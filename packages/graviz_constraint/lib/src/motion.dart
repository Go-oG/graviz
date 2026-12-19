import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';

import 'constraint_set.dart';
import 'engine/measurement.dart';
import 'engine/types.dart';

/// deltaRelative 分别使用起终点的水平和垂直位移，pathRelative 沿路径和法线，
/// parentRelative 使用父容器扣除当前节点宽高后的可用范围。
enum MotionPosition { deltaRelative, pathRelative, parentRelative }

/// 单个节点的稀疏关键帧。未指定的属性沿各自的轨道继续插值。
/// left/top、宽高、平移使用逻辑像素，rotation 使用顺时针角度。
class MotionKey {
  final MotionPosition position;
  final double? percentX, percentY;
  final double? left, top, width, height;
  final double? translationX, translationY, rotation, scaleX, scaleY, opacity;

  const MotionKey({
    this.position = MotionPosition.deltaRelative,
    this.percentX,
    this.percentY,
    this.left,
    this.top,
    this.width,
    this.height,
    this.translationX,
    this.translationY,
    this.rotation,
    this.scaleX,
    this.scaleY,
    this.opacity,
  });

  void _validate(String id) {
    for (final v in [
      percentX,
      percentY,
      left,
      top,
      width,
      height,
      translationX,
      translationY,
      rotation,
      scaleX,
      scaleY,
      opacity,
    ]) {
      if (v != null && !v.isFinite) {
        throw ArgumentError('Non-finite motion key for "$id"');
      }
    }
    for (final v in [width, height, scaleX, scaleY, opacity]) {
      if (v != null && v < 0) {
        throw ArgumentError('Negative size, scale or opacity for "$id"');
      }
    }
    if ((opacity ?? 1) > 1) {
      throw ArgumentError('Opacity must be in [0, 1] for "$id"');
    }
    if ((left != null || top != null) &&
        (percentX != null || percentY != null)) {
      throw ArgumentError('Choose absolute or relative coordinates for "$id"');
    }
  }
}

/// 进度位于 (0, 1)。可求解完整的中间布局，也可只为部分节点指定属性。
/// curve 作用于抵达该帧的各段，未设置时继承过渡曲线。
class MotionKeyframe {
  final double progress;
  final ConstraintSet? constraintSet;
  final Map<String, MotionKey> targets;
  final Curve? curve;

  const MotionKeyframe(
    this.progress, {
    this.constraintSet,
    this.targets = const {},
    this.curve,
  });
}

/// 一个可正放、反放或按进度采样的过渡。曲线逐段应用，保证准确经过关键帧。
class MotionTransition {
  final ConstraintSet start;
  final ConstraintSet end;
  final Duration duration;
  final Curve curve;
  final List<MotionKeyframe> keyframes;

  const MotionTransition({
    required this.start,
    required this.end,
    this.duration = const Duration(milliseconds: 300),
    this.curve = Curves.linear,
    this.keyframes = const [],
  });

  List<MotionKeyframe> _ordered() {
    if (duration.isNegative) throw ArgumentError.value(duration, 'duration');
    final frames = keyframes.toList()
      ..sort((a, b) => a.progress.compareTo(b.progress));
    var previous = 0.0;
    for (final frame in frames) {
      final p = frame.progress;
      if (!p.isFinite || p <= previous || p >= 1) {
        throw ArgumentError.value(
          p,
          'progress',
          'Use unique keyframes inside (0, 1)',
        );
      }
      previous = p;
      for (final entry in frame.targets.entries) {
        entry.value._validate(entry.key);
      }
    }
    return frames;
  }

  /// 仅在编译时调用 measure，每个独立的约束集最多求解一次。
  MotionTimeline resolve(
    ConstraintLayoutResult Function(ConstraintSet) measure, {
    MotionFrame? from,
  }) {
    final frames = _ordered();
    final cache = <ConstraintSet, MotionFrame>{};
    MotionFrame solve(ConstraintSet set) =>
        cache.putIfAbsent(set, () => MotionFrame.fromLayout(measure(set)));
    var first = from ?? solve(start);
    final last = solve(end);
    if (from != null &&
        !setEquals(first.nodes.keys.toSet(), last.nodes.keys.toSet())) {
      // 切换布局的同时，数据源也可能增删节点。新节点在目标位置淡入。
      first = MotionFrame(first.size, {
        for (final entry in last.nodes.entries)
          entry.key:
              first.nodes[entry.key] ??
              MotionNodeFrame(rect: entry.value.rect, opacity: 0),
      });
    }
    final timeline = MotionTimeline._(first, last, curve);
    for (final frame in frames) {
      final p = frame.progress;
      final ease = frame.curve ?? curve;
      if (frame.constraintSet case final set?) {
        timeline._addLayout(p, solve(set), ease);
      }
    }
    // 先处理宽高，再按关键帧实际尺寸将左上角、父容器百分比换算到中心轨道。
    for (final frame in frames) {
      for (final entry in frame.targets.entries) {
        final node = timeline._nodes[entry.key];
        if (node == null) {
          throw ArgumentError('Unknown motion target "${entry.key}"');
        }
        node.addAttributes(frame.progress, entry.value, frame.curve ?? curve);
      }
    }
    for (final frame in frames) {
      for (final entry in frame.targets.entries) {
        final node = timeline._nodes[entry.key]!;
        node.addPosition(
          frame.progress,
          entry.value,
          frame.curve ?? curve,
          timeline._sizeAt(frame.progress),
        );
      }
    }
    return timeline;
  }
}

/// 单帧的实际布局矩形已包含平移。缩放和旋转围绕矩形中心绘制。
@immutable
class MotionNodeFrame {
  final Rect rect;
  final Visibility visibility;
  final double opacity;
  final double rotation;
  final double scaleX;
  final double scaleY;

  const MotionNodeFrame({
    required this.rect,
    this.visibility = Visibility.visible,
    this.opacity = 1,
    this.rotation = 0,
    this.scaleX = 1,
    this.scaleY = 1,
  });

  bool get isVisible =>
      visibility == Visibility.visible &&
      opacity > 0 &&
      scaleX > 0 &&
      scaleY > 0;
}

@immutable
class MotionFrame {
  final Size size;
  final Map<String, MotionNodeFrame> nodes;

  MotionFrame(this.size, Map<String, MotionNodeFrame> nodes)
    : nodes = Map.unmodifiable(nodes);

  factory MotionFrame.fromLayout(ConstraintLayoutResult result) =>
      MotionFrame(result.size, {
        for (final node in result.nodes.values)
          if (!node.isVirtual)
            node.id: MotionNodeFrame(
              rect: node.rect,
              visibility: node.nodeVisibility,
              opacity: node.isVisible ? 1 : 0,
            ),
      });

  MotionNodeFrame operator [](String id) =>
      nodes[id] ?? (throw ArgumentError('Unknown motion target "$id"'));
}

class MotionTimeline {
  final MotionFrame _start;
  final MotionFrame _end;
  final _Track _width;
  final _Track _height;
  final Map<String, _NodeTracks> _nodes;

  MotionTimeline._(this._start, this._end, Curve curve)
    : _width = _Track(_start.size.width, _end.size.width, curve),
      _height = _Track(_start.size.height, _end.size.height, curve),
      _nodes = {
        for (final id in _end.nodes.keys)
          id: _NodeTracks(_start.nodes[id] ?? _end[id], _end[id], curve),
      };

  void _addLayout(double p, MotionFrame frame, Curve curve) {
    _width.add(p, frame.size.width, curve);
    _height.add(p, frame.size.height, curve);
    for (final entry in _nodes.entries) {
      entry.value.addLayout(p, frame[entry.key], curve);
    }
  }

  Size _sizeAt(double p) =>
      Size(math.max(0, _width.at(p)), math.max(0, _height.at(p)));

  MotionFrame sample(double progress) {
    _checkProgress(progress);
    if (progress == 0) return _start;
    if (progress == 1) return _end;
    return MotionFrame(_sizeAt(progress), {
      for (final entry in _nodes.entries)
        entry.key: entry.value.sample(progress),
    });
  }
}

void _checkProgress(double p) {
  if (!p.isFinite || p < 0 || p > 1) {
    throw ArgumentError.value(p, 'progress', 'Expected a value in [0, 1]');
  }
}

typedef _Point = ({double time, double value, Curve curve});

class _Track {
  final List<_Point> points;
  _Track(double a, double b, Curve curve)
    : points = [
        (time: 0, value: a, curve: curve),
        (time: 1, value: b, curve: curve),
      ];

  void add(double p, double? value, Curve curve) {
    if (value == null) return;
    final i = points.indexWhere((point) => point.time >= p);
    final point = (time: p, value: value, curve: curve);
    if (points[i].time == p) {
      points[i] = point;
    } else {
      points.insert(i, point);
    }
  }

  double at(double p) {
    var next = 0;
    while (points[next].time < p) {
      next++;
    }
    final b = points[next];
    if (b.time == p) return b.value;
    final a = points[next - 1];
    if (a.value == b.value) return a.value;
    final t = b.curve.transform((p - a.time) / (b.time - a.time));
    return a.value + (b.value - a.value) * t;
  }
}

class _NodeTracks {
  final MotionNodeFrame start, end;
  final _Track x, y, width, height, opacity, rotation, scaleX, scaleY, tx, ty;
  final Map<double, Visibility> states;

  _NodeTracks(this.start, this.end, Curve curve)
    : x = _Track(start.rect.center.dx, end.rect.center.dx, curve),
      y = _Track(start.rect.center.dy, end.rect.center.dy, curve),
      width = _Track(start.rect.width, end.rect.width, curve),
      height = _Track(start.rect.height, end.rect.height, curve),
      opacity = _Track(start.opacity, end.opacity, curve),
      rotation = _Track(start.rotation, end.rotation, curve),
      scaleX = _Track(start.scaleX, end.scaleX, curve),
      scaleY = _Track(start.scaleY, end.scaleY, curve),
      tx = _Track(0, 0, curve),
      ty = _Track(0, 0, curve),
      states = {0: start.visibility, 1: end.visibility};

  void addLayout(double p, MotionNodeFrame node, Curve curve) {
    x.add(p, node.rect.center.dx, curve);
    y.add(p, node.rect.center.dy, curve);
    width.add(p, node.rect.width, curve);
    height.add(p, node.rect.height, curve);
    opacity.add(p, node.opacity, curve);
    states[p] = node.visibility;
  }

  void addAttributes(double p, MotionKey key, Curve curve) {
    width.add(p, key.width, curve);
    height.add(p, key.height, curve);
    rotation.add(p, key.rotation, curve);
    scaleX.add(p, key.scaleX, curve);
    scaleY.add(p, key.scaleY, curve);
    opacity.add(p, key.opacity, curve);
    tx.add(p, key.translationX, curve);
    ty.add(p, key.translationY, curve);
  }

  void addPosition(double p, MotionKey key, Curve curve, Size parent) {
    final w = width.at(p), h = height.at(p);
    if (key.left != null) x.add(p, key.left! + w / 2, curve);
    if (key.top != null) y.add(p, key.top! + h / 2, curve);
    final px = key.percentX, py = key.percentY;
    if (px == null && py == null) return;
    final origin = start.rect.center;
    final delta = end.rect.center - origin;
    switch (key.position) {
      case MotionPosition.deltaRelative:
        if (px != null) x.add(p, origin.dx + delta.dx * px, curve);
        if (py != null) y.add(p, origin.dy + delta.dy * py, curve);
      case MotionPosition.parentRelative:
        if (px != null) x.add(p, (parent.width - w) * px + w / 2, curve);
        if (py != null) y.add(p, (parent.height - h) * py + h / 2, curve);
      case MotionPosition.pathRelative:
        final center =
            origin +
            delta * (px ?? p) +
            Offset(-delta.dy, delta.dx) * (py ?? 0);
        x.add(p, center.dx, curve);
        y.add(p, center.dy, curve);
    }
  }

  MotionNodeFrame sample(double p) {
    final alpha = opacity.at(p).clamp(0.0, 1.0);
    return MotionNodeFrame(
      rect: Rect.fromCenter(
        center: Offset(x.at(p) + tx.at(p), y.at(p) + ty.at(p)),
        width: math.max(0, width.at(p)),
        height: math.max(0, height.at(p)),
      ),
      visibility:
          states[p] ?? (alpha > 0 ? Visibility.visible : Visibility.invisible),
      opacity: alpha,
      rotation: rotation.at(p),
      scaleX: math.max(0, scaleX.at(p)),
      scaleY: math.max(0, scaleY.at(p)),
    );
  }
}

/// 按名称组织可复用的约束集。显式定义的方向优先，其次反放反向过渡，
/// 没有配置的状态对使用默认时长和缓动。
class MotionScene {
  final Map<String, ConstraintSet> states;
  final Duration duration;
  final Curve curve;
  final Map<(ConstraintSet, ConstraintSet), MotionTransition> _routes = {};

  MotionScene({
    required Map<String, ConstraintSet> states,
    Iterable<MotionTransition> transitions = const [],
    this.duration = const Duration(milliseconds: 300),
    this.curve = Curves.linear,
  }) : states = Map.unmodifiable(states) {
    if (duration.isNegative) throw ArgumentError.value(duration, 'duration');
    final sets = states.values.toSet();
    if (sets.isEmpty || sets.length != states.length) {
      throw ArgumentError('MotionScene needs distinct named constraint sets');
    }
    for (final transition in transitions) {
      transition._ordered();
      final route = (transition.start, transition.end);
      if (!sets.contains(route.$1) ||
          !sets.contains(route.$2) ||
          _routes.containsKey(route)) {
        throw ArgumentError('Unknown or duplicate MotionScene transition');
      }
      _routes[route] = transition;
    }
  }

  ConstraintSet operator [](String name) =>
      states[name] ?? (throw ArgumentError.value(name, 'state'));
}

/// 由调用者提供 vsync 并负责 dispose。可以让多个面板和图表共用进度。
class MotionController implements Listenable {
  final AnimationController _clock;
  final MotionScene? _scene;
  MotionTransition _transition;
  ({MotionTransition transition, double progress})? _interrupted;

  factory MotionController({
    required TickerProvider vsync,
    required MotionTransition transition,
    double progress = 0,
  }) {
    _checkProgress(progress);
    transition._ordered();
    return MotionController._(vsync, transition, progress, null);
  }

  MotionController._(
    TickerProvider vsync,
    this._transition,
    double progress,
    this._scene,
  ) : _clock = AnimationController(
        vsync: vsync,
        duration: _transition.duration,
        value: progress,
      );

  MotionController.at({
    required TickerProvider vsync,
    required ConstraintSet constraintSet,
  }) : this._(
         vsync,
         MotionTransition(start: constraintSet, end: constraintSet),
         1,
         null,
       );

  factory MotionController.forScene({
    required TickerProvider vsync,
    required MotionScene scene,
    required String initialState,
  }) {
    final initial = scene[initialState];
    return MotionController._(
      vsync,
      MotionTransition(start: initial, end: initial),
      1,
      scene,
    );
  }

  ConstraintSet? get currentSet {
    if (progress == 1) return transition.end;
    if (progress == 0 && _interrupted == null) return transition.start;
    return null;
  }

  String? get currentState {
    final set = currentSet;
    return _scene?.states.entries.where((e) => e.value == set).firstOrNull?.key;
  }

  TickerFuture transitionToState(String name) {
    final scene = _scene;
    if (scene == null) {
      throw StateError(
        'Use MotionController.forScene to address states by name',
      );
    }
    final target = scene[name];
    final from = currentSet;
    if (from == target) {
      stop();
      return TickerFuture.complete();
    }
    if (from == null) {
      if (target == transition.end) return forward();
      if (_interrupted == null && target == transition.start) return reverse();
    } else {
      final direct = scene._routes[(from, target)];
      if (direct != null) return play(direct);
      final reversed = scene._routes[(target, from)];
      if (reversed != null) {
        _interrupted = null;
        _transition = reversed;
        _clock.duration = reversed.duration;
        return _clock.reverse(from: 1);
      }
    }
    return transitionTo(target, duration: scene.duration, curve: scene.curve);
  }

  MotionTransition get transition => _transition;
  Animation<double> get animation => _clock.view;
  bool get isAnimating => _clock.isAnimating;
  double get progress => _clock.value;
  set progress(double value) {
    _checkProgress(value);
    _clock.value = value;
  }

  @override
  void addListener(VoidCallback listener) => _clock.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => _clock.removeListener(listener);

  TickerFuture forward() => _clock.forward();
  TickerFuture reverse() => _clock.reverse();
  void stop() => _clock.stop();

  TickerFuture animateTo(double value, {Duration? duration}) {
    _checkProgress(value);
    if (duration != null && duration.isNegative) {
      throw ArgumentError.value(duration, 'duration');
    }
    return _clock.animateTo(value, duration: duration);
  }

  /// 直接从给定过渡的起点播放。若希望从屏幕当前状态接续，使用 transitionTo。
  TickerFuture play(MotionTransition next) {
    next._ordered();
    _interrupted = null;
    _transition = next;
    _clock.duration = next.duration;
    return _clock.forward(from: 0);
  }

  /// 在中途改换目标时以当前帧为起点，保留几何、透明度及变换。
  TickerFuture transitionTo(
    ConstraintSet target, {
    Duration duration = const Duration(milliseconds: 300),
    Curve curve = Curves.linear,
    List<MotionKeyframe> keyframes = const [],
  }) {
    final next = MotionTransition(
      start: progress == 1 ? transition.end : transition.start,
      end: target,
      duration: duration,
      curve: curve,
      keyframes: keyframes,
    );
    next._ordered();
    if (progress > 0 && progress < 1) {
      _interrupted = (transition: transition, progress: progress);
    } else if (progress == 1) {
      _interrupted = null;
    }
    _transition = next;
    _clock.duration = duration;
    return _clock.forward(from: 0);
  }

  void dispose() => _clock.dispose();
}

/// 每个消费端独立保存测量结果，共享控制器不会共享不同视口的坐标。
@internal
class MotionSampler {
  MotionTimeline? _timeline;
  MotionTransition? _transition;
  MotionFrame? _from;
  bool _dirty = true;

  void invalidate() => _dirty = true;

  MotionFrame sample(
    MotionController controller,
    ConstraintLayoutResult Function(ConstraintSet) measure, {
    bool dry = false,
  }) {
    final next = controller.transition;
    final changed =
        !identical(_transition, next) ||
        (_from != null && controller._interrupted == null);
    var from = _from;
    if (changed) {
      final previous = controller._interrupted;
      from = null;
      if (previous != null) {
        final old = identical(_transition, previous.transition)
            ? _timeline
            : null;
        from = (old ?? previous.transition.resolve(measure)).sample(
          previous.progress,
        );
      }
    }
    final timeline = changed || _dirty || dry
        ? next.resolve(measure, from: from)
        : _timeline!;
    if (!dry) {
      _timeline = timeline;
      _from = from;
      _transition = next;
      _dirty = false;
    }
    return timeline.sample(controller.progress);
  }
}
