import 'dart:math';
import 'dart:ui';

import 'package:d_util/d_util.dart';

///EMA 平滑
class EMATracker<E> {
  final double Function(E value) valueFun;
  final int period;
  final int? windowSize;
  late final double alpha;
  final List<double> _emaValues = [];
  bool _initialized = false;

  EMATracker(this.valueFun, {double? alpha, this.windowSize, this.period = 10}) {
    checkArgs(period > 0);
    if (alpha != null && alpha > 0) {
      this.alpha = alpha;
    } else {
      this.alpha = 2 / (period + 1);
    }
  }

  void add(E data) {
    final value = valueFun(data);
    if (!_initialized) {
      _emaValues.add(value);
      _initialized = true;
    } else {
      final prev = _emaValues.last;
      final ema = alpha * value + (1 - alpha) * prev;
      _emaValues.add(ema);
    }
    if (windowSize != null && windowSize! > 1 && _emaValues.length > windowSize!) {
      _emaValues.removeAt(0);
    }
  }

  void addAll(Iterable<E> datas) {
    for (var data in datas) {
      add(data);
    }
  }

  List<double> get values => List.unmodifiable(_emaValues);

  double? get latest => _emaValues.isNotEmpty ? _emaValues.last : null;

  void reset() {
    _emaValues.clear();
    _initialized = false;
  }

  int get length => _emaValues.length;
}

///SMA 平滑
class SMATracker<E> {
  final double Function(E value) valueFun;
  final int windowSize;
  final List<double> _window = [];
  double _sum = 0.0;

  SMATracker(this.valueFun, {this.windowSize = 10}) : assert(windowSize > 0);

  void add(E data) {
    final value = valueFun(data);

    _window.add(value);
    _sum += value;

    if (_window.length > windowSize) {
      _sum -= _window.removeAt(0);
    }
  }

  double? get latest => _window.length == windowSize ? (_sum / windowSize) : null;

  List<double> get values => List.unmodifiable(_window);

  void reset() {
    _window.clear();
    _sum = 0.0;
  }

  int get length => _window.length;
}

///KDE 实现
class KdeEstimator {
  final List<double> data;
  final double bandwidth;
  final KdeKernel kernel;

  KdeEstimator(this.data, {double? bandwidth, this.kernel = KdeKernel.gaussian})
    : assert(data.isNotEmpty),
      bandwidth = _normalizeBandwidth(bandwidth ?? _silvermanBandwidth(data));

  double _kernelFn(double u) {
    switch (kernel) {
      case KdeKernel.gaussian:
        return (1 / sqrt(2 * pi)) * exp(-0.5 * u * u);
      case KdeKernel.epanechnikov:
        return (u.abs() <= 1) ? (0.75 * (1 - u * u)) : 0.0;
      case KdeKernel.uniform:
        return (u.abs() <= 1) ? 0.5 : 0.0;
    }
  }

  /// Silverman 带宽估计
  static double _silvermanBandwidth(List<double> data) {
    final n = data.length;
    final std = _standardDeviation(data);
    return 1.06 * std * pow(n, -1 / 5);
  }

  static double _standardDeviation(List<double> values) {
    final mean = values.reduce((a, b) => a + b) / values.length;
    final sumSq = values.fold(0.0, (sum, x) => sum + pow(x - mean, 2));
    return sqrt(sumSq / values.length);
  }

  static double _normalizeBandwidth(double value) {
    return value > 0 && value.isFinite ? value : 1.0;
  }

  double estimateAt(double x) {
    final n = data.length;
    double sum = 0;
    for (final xi in data) {
      final u = (x - xi) / bandwidth;
      sum += _kernelFn(u);
    }
    return sum / (n * bandwidth);
  }

  List<Offset> estimateDensityCurve({required double xMin, required double xMax, int steps = 100}) {
    final List<Offset> result = [];
    final stepSize = (xMax - xMin) / (steps - 1);

    for (int i = 0; i < steps; i++) {
      final x = xMin + i * stepSize;
      final y = estimateAt(x);
      result.add(Offset(x, y));
    }
    return result;
  }
}

enum KdeKernel { gaussian, epanechnikov, uniform }
