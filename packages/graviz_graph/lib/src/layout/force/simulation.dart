import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

int _initialRadius = 10;
double _initialAngle = pi * (3 - sqrt(5));

class GForceSimulation<V, E> extends BaseAnimNode {
  static const int optMaxCount = 25;
  final Context context;
  final List<GForce> _forces = [];

  VoidCallback repaint;
  ForceGraph<V, E>? _graph;
  List<Vertex<V>> _vertices = const [];
  List<GForceVertexAttr> _attrs = const [];
  Float64List _prevState = Float64List(0);

  ///温度相关配置
  late double _temperature;
  late double _minTemp;
  late double _temperatureDecay;

  double _temperatureTarget = 0;
  double _velocityDecay = 0.6;

  LCG _random = DefaultLCG();

  ///======其它属性=======
  Size viewSize = Size.zero;

  ///性能优化相关的
  bool optPerformance = false;
  int _optCount = 0;

  /// 0为稳定态 1为非稳定态
  int _optSD = 1;

  VoidCallback? _end;
  set onEnd(VoidCallback c) => _end = c;

  GForceSimulation(
    this.context,
    this.repaint,
    ForceGraph<V, E> graph, {
    double temperature = 1,
    double minTemperature = 0.001,
    double? temperatureDecay,
    double temperatureTarget = 0,
    double velocityDecay = 0.6,
  }) {
    _temperature = temperature;
    _minTemp = minTemperature;
    _temperatureTarget = temperatureTarget;
    _velocityDecay = velocityDecay;
    _temperatureDecay = temperatureDecay ?? (1.0 - pow(_minTemp, 1 / 300));
    setGraph(graph);
  }

  void start(AnimScheduler as) {
    stop();
    _optCount = 0;
    _optSD = 1;
    reset();
    as.addAnimation(this);

    // ///永远不会停止的动画，必须显式调用停止的方法才会停止
    // _ticker = Ticker((d) {
    //   _step();
    //   if (isRunning && optPerformance && _optSD == 0) {
    //     _optCount += 1;
    //   } else {
    //     _optCount = 0;
    //   }
    //   if (_optCount >= optMaxCount) {
    //     stop();
    //   }
    // });
    // await _ticker!.start();
    // _ticker = null;
    // _end?.call();
  }

  void restart(AnimScheduler as) {
    _optCount = 0;
    _optSD = 1;
    if (isRunning) return;
    start(as);
  }

  @override
  void stop() {
    super.stop();
    _optCount = 0;
    _optSD = 1;
  }

  @override
  void dispose() {
    stop();
    for (var value in _forces) {
      try {
        value.onFinish();
      } catch (e) {
        logE(e);
      }
    }
    _forces.clear();
    _end = null;
    super.dispose();
  }

  @override
  AnimFrameResult onFrame(int beginMicros, int nowMicros, int deltaMicros) {
    tick(iterations: 1, byUser: false);
    repaint();
    if (_temperature < _minTemp) {
      _end?.call();
      return AnimFrameResult.completed;
    }

    if (shouldStopAfterTick()) {
      _end?.call();
      return AnimFrameResult.completed;
    }

    if (optPerformance && _optSD == 0) {
      return AnimFrameResult.completedNoRepaint;
    }
    return AnimFrameResult.repaint;
  }

  bool shouldStopAfterTick() {
    if (_temperature < _minTemp) {
      return true;
    }
    if (optPerformance && _optSD == 0) {
      _optCount += 1;
    } else {
      _optCount = 0;
    }
    return _optCount >= optMaxCount;
  }

  GForceSimulation tick({int iterations = 1, bool byUser = true}) {
    final attrs = _attrs;
    final n = attrs.length;
    if (n == 0) {
      return this;
    }

    final trackStability = optPerformance && !byUser;
    if (trackStability && _prevState.length != n * 4) {
      _prevState = Float64List(n * 4);
    }
    final prevState = _prevState;
    final forces = _forces;
    final forceCount = forces.length;
    final velocityDecay = _velocityDecay;

    for (var k = 0; k < iterations; ++k) {
      _temperature += (_temperatureTarget - _temperature) * _temperatureDecay;
      for (var f = 0; f < forceCount; ++f) {
        forces[f].force(_temperature);
      }
      final recordInitial = k == 0 && trackStability;
      for (var i = 0; i < n; ++i) {
        final lr = attrs[i];
        if (recordInitial) {
          final base = i << 2;
          prevState[base] = lr.x;
          prevState[base + 1] = lr.y;
          prevState[base + 2] = lr.vx;
          prevState[base + 3] = lr.vy;
        }

        final fx = lr.fx;
        if (fx == null) {
          lr.vx *= velocityDecay;
          lr.x += lr.vx;
        } else {
          lr.x = fx;
          lr.vx = 0;
        }

        final fy = lr.fy;
        if (fy == null) {
          lr.vy *= velocityDecay;
          lr.y += lr.vy;
        } else {
          lr.y = fy;
          lr.vy = 0;
        }
      }
    }

    ///评估稳定性
    if (trackStability) {
      _optSD = _evaluatingStability(attrs, prevState, n) ? 0 : 1;
    } else {
      _optSD = 1;
    }
    return this;
  }

  bool _evaluatingStability(
    List<GForceVertexAttr> attrs,
    Float64List prevState,
    int n,
  ) {
    int positionCount = 0;
    int velCount = 0;
    final minPixelFactory = 0.9 / context.devicePixelRatio;

    for (var i = 0; i < n; ++i) {
      final lr = attrs[i];
      final base = i << 2;

      ///满足位置不在改变
      if ((lr.x - prevState[base]).abs() < minPixelFactory &&
          (lr.y - prevState[base + 1]).abs() < minPixelFactory) {
        positionCount += 1;
      }

      ///满足速度最小变化量
      if ((lr.vx - prevState[base + 2]).abs() < minPixelFactory &&
          (lr.vy - prevState[base + 3]).abs() < minPixelFactory) {
        velCount += 1;
      }
    }

    if (n <= 20) {
      return (positionCount >= n && velCount >= n);
    }
    int maxN = (n * 0.038).round();
    if (maxN < 2) {
      maxN = 2;
    }
    int c1 = n - positionCount;
    int c2 = n - velCount;
    return c1 <= maxN && c2 <= maxN;
  }

  GForceSimulation setGraph(ForceGraph<V, E> graph) {
    _graph = graph;
    _vertices = graph.vertices;
    _attrs = graph.vertexAttrs;
    _initializeNodes(_attrs);
    for (var value in _forces) {
      _initializeForce(value);
    }
    return this;
  }

  ///[_temperature]类似于模拟退火中的温度,它会随着时间的推移而减少。
  ///当[_temperature]达到[_minTemp]时，模拟停止。
  /// [_temperature]范围为 `[0,1]`
  GForceSimulation temperature(double value) {
    _temperature = value;
    return this;
  }

  /// 设置[_minTemp],其范围为`[0,1]`
  ///若当前的temperature小于[_minTemp]时，模拟器将停止。
  GForceSimulation minTemperature(double value) {
    _minTemp = value;
    return this;
  }

  /// 设置[_temperature]衰减速率，其范围为`[0,1]`
  ///衰减率决定了 [_temperature] 插值到 [_temperatureTarget] 的速度
  ///由于 [_temperatureTarget]默认为零，因此默认情况下它控制模拟冷却的速度。
  ///较高的衰减率会使模拟更快地稳定下来，但有陷入局部最小值的风险；
  ///较低的值会导致模拟运行时间更长，但通常会收敛到更好的布局。
  ///要让模拟在当前[_temperature]下永远运行,则可将 [_temperatureDecay]设置为0;或者
  ///将[_temperatureTarget] 设置为 大于 [_minTemp]。
  GForceSimulation temperatureDecay(double value) {
    if (value < 0 || value > 1) {
      throw ArgumentError('alphaDecay must >=0 and <=1');
    }
    _temperatureDecay = value;
    return this;
  }

  GForceSimulation temperaTarget(double value) {
    if (value < 0 || value > 1) {
      throw ArgumentError('temperaTarget must >=0 and <=1');
    }
    _temperatureTarget = value;
    return this;
  }

  /// 设置速度衰减因子，其范围为 `[0,1]`，默认为 0.6
  ///衰减因子类似于大气摩擦；在tick期间施加任何力后，每个节点的速度乘以 1- decay。
  ///与[_temperatureDecay]一样，较小的[_velocityDecay]可能会收敛到更好的解决方案，但存在数值不稳定和振荡的风险。
  GForceSimulation velocityDecay(double value) {
    if (value < 0 || value > 1) {
      throw FlutterError('velocityDecay must >=0 and <=1');
    }
    _velocityDecay = 1 - value;
    return this;
  }

  ///设置用于生成随机数的函数
  ///这应该是一个返回 [0,1)(不含1)之间数字的函数。
  ///默认为[DefaultLCG]。
  GForceSimulation randomSource(LCG lcg) {
    _random = lcg;
    for (var value in _forces) {
      _initializeForce(value);
    }
    return this;
  }

  GForceSimulation addForce(GForce f) {
    removeForce(f);
    _forces.add(_initializeForce(f));
    return this;
  }

  GForceSimulation removeForce(GForce f) {
    _forces.remove(f);
    return this;
  }

  Vertex<V>? find(num x, num y, [num? radius]) {
    final attrs = _attrs;
    final vertices = _vertices;
    if (attrs.isEmpty) {
      return null;
    }

    Vertex<V>? closest;
    double limit = radius == null
        ? double.infinity
        : (radius * radius).toDouble();
    final xd = x.toDouble();
    final yd = y.toDouble();
    for (var i = 0; i < attrs.length; i++) {
      final lr = attrs[i];
      final dx = xd - lr.x;
      final dy = yd - lr.y;
      final d2 = dx * dx + dy * dy;
      if (d2 < limit) {
        closest = vertices[i];
        limit = d2;
      }
    }
    return closest;
  }

  ///初始化节点数据对节点进行索引相关的赋值
  void _initializeNodes(List<GForceVertexAttr> attrs) {
    for (var i = 0; i < attrs.length; i++) {
      final lr = attrs[i];
      lr.index = i;
      final fx = lr.fx;
      final fy = lr.fy;
      if (fx != null) {
        lr.x = fx;
      }
      if (fy != null) {
        lr.y = fy;
      }

      if (!lr.x.isFinite || !lr.y.isFinite) {
        final radius = _initialRadius * sqrt(0.5 + i);
        final angle = i * _initialAngle;
        lr.x = radius * cos(angle);
        lr.y = radius * sin(angle);
      }

      if (!lr.vx.isFinite || !lr.vy.isFinite) {
        lr.vx = lr.vy = 0;
      }
    }
  }

  GForce _initializeForce(GForce force) {
    force.initialize(context, _graph!, _random, viewSize);
    return force;
  }
}
