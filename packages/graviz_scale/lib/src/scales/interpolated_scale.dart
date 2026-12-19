import 'package:d_util/d_util.dart';
import 'package:graviz_scale/graviz_scale.dart';

import '../utils.dart' show ValueNormalizer;

/// 使用自定义 lerp 在两个 range 值之间插值的尺度
class InterpolatedScale<V> extends Scale<num, V, num?> {
  final ScaleType _scaleType;
  final ValueNormalizer _normalizer;
  final double exponent;
  final ValueLerp<V> lerp;

  InterpolatedScale({
    required num domainMin,
    required num domainMax,
    required V rangeMin,
    required V rangeMax,
    required this.lerp,
    ScaleType scaleType = ScaleType.linear,
    this.exponent = 2,
  }) : _scaleType = scaleType,
       _normalizer = ValueNormalizer(domainMin, domainMax, scaleType, exponent),
       super(domain: [domainMin, domainMax], range: [rangeMin, rangeMax]) {
    checkArgs(domainMax > domainMin, 'domainMax must > domainMin');
  }

  @override
  ScaleType get scaleType => _scaleType;

  @override
  V? map(num x) {
    final t = clampT(_normalizer.normalize(x));
    return lerp(range.first, range.last, t);
  }

  @override
  num? invert(V x) =>
      throw UnsupportedError('InterpolatedScale does not support invert');
}

/// 使用多个 stops 和 range 值进行分段插值的尺度
class PiecewiseScale<V> extends Scale<num, V, num?> {
  final ScaleType _scaleType;
  final ValueNormalizer _normalizer;
  final double exponent;
  final List<double> stops;
  late final List<double> _invSpans;
  final ValueLerp<V> lerp;

  PiecewiseScale({
    required num domainMin,
    required num domainMax,
    required List<V> ranges,
    required List<double> stops,
    required this.lerp,
    ScaleType scaleType = ScaleType.linear,
    this.exponent = 2,
  }) : _scaleType = scaleType,
       _normalizer = ValueNormalizer(domainMin, domainMax, scaleType, exponent),
       stops = List.unmodifiable(stops),
       super(domain: [domainMin, domainMax], range: ranges) {
    checkArgs(domainMax > domainMin, 'domainMax must > domainMin');
    checkArgs(ranges.length >= 2, 'ranges length must >= 2');
    checkArgs(
      stops.length == ranges.length,
      'stops length must equal ranges length',
    );
    checkArgs(
      stops.first == 0 && stops.last == 1,
      'stops must start with 0 and end with 1',
    );
    _invSpans = List.generate(stops.length - 1, (i) {
      final span = stops[i + 1] - stops[i];
      checkArgs(span >= 0, 'stops must be ascending');
      return span == 0 ? 0.0 : 1 / span;
    }, growable: false);
  }

  @override
  ScaleType get scaleType => _scaleType;

  @override
  V? map(num x) {
    final normalized = clampT(_normalizer.normalize(x));
    final index = _findSegmentIndex(normalized, stops);
    final localT = clampT((normalized - stops[index]) * _invSpans[index]);
    return lerp(range[index], range[index + 1], localT);
  }

  @override
  num? invert(V x) =>
      throw UnsupportedError('PiecewiseScale does not support invert');
}

/// 根据归一化位置查找所在分段索引
int _findSegmentIndex(double t, List<double> stops) {
  final last = stops.length - 2;
  if (t <= stops.first) return 0;
  if (t >= stops.last) return last;
  var lo = 0;
  var hi = stops.length - 1;
  while (lo < hi) {
    final mid = (lo + hi) >> 1;
    if (stops[mid] <= t) {
      lo = mid + 1;
    } else {
      hi = mid;
    }
  }
  return (lo - 1).clamp(0, last);
}
