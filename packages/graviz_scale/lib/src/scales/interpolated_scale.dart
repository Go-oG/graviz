import 'package:d_util/d_util.dart';
import 'package:graviz_scale/graviz_scale.dart';

/// 使用自定义 lerp 在两个 range 值之间插值的尺度
class InterpolatedScale<V> extends Scale<num, V, num?> {
  final ScaleType _scaleType;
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
       super(domain: [domainMin, domainMax], range: [rangeMin, rangeMax]) {
    checkArgs(domainMax > domainMin, 'domainMax must > domainMin');
    _checkScaleType(scaleType, exponent);
  }

  @override
  ScaleType get scaleType => _scaleType;

  @override
  V? map(num x) {
    final t = ScaleUtils.normalizeValue(x, domain.first, domain.last, _scaleType, exponent).clamp(0.0, 1.0);
    return lerp(range.first, range.last, t.toDouble());
  }

  @override
  num? invert(V x) => throw UnsupportedError('InterpolatedScale does not support invert');
}

/// 使用多个 stops 和 range 值进行分段插值的尺度
class PiecewiseScale<V> extends Scale<num, V, num?> {
  final ScaleType _scaleType;
  final double exponent;
  final List<double> stops;
  final ValueLerp<V> lerp;

  PiecewiseScale({
    required num domainMin,
    required num domainMax,
    required List<V> ranges,
    required this.stops,
    required this.lerp,
    ScaleType scaleType = ScaleType.linear,
    this.exponent = 2,
  }) : _scaleType = scaleType,
       super(domain: [domainMin, domainMax], range: ranges) {
    checkArgs(domainMax > domainMin, 'domainMax must > domainMin');
    checkArgs(ranges.length >= 2, 'ranges length must >= 2');
    checkArgs(stops.length == ranges.length, 'stops length must equal ranges length');
    checkArgs(stops.first == 0 && stops.last == 1, 'stops must start with 0 and end with 1');
    for (var i = 1; i < stops.length; i += 1) {
      checkArgs(stops[i] >= stops[i - 1], 'stops must be ascending');
    }
    _checkScaleType(scaleType, exponent);
  }

  @override
  ScaleType get scaleType => _scaleType;

  @override
  V? map(num x) {
    final t = ScaleUtils.normalizeValue(x, domain.first, domain.last, _scaleType, exponent).clamp(0.0, 1.0);
    final normalized = t.toDouble();
    final index = _findSegmentIndex(normalized, stops);
    final s0 = stops[index];
    final s1 = stops[index + 1];
    final localT = s1 <= s0 ? 0.0 : ((normalized - s0) / (s1 - s0)).clamp(0.0, 1.0);
    return lerp(range[index], range[index + 1], localT.toDouble());
  }

  @override
  num? invert(V x) => throw UnsupportedError('PiecewiseScale does not support invert');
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

void _checkScaleType(ScaleType scaleType, num exponent) {
  if (scaleType == ScaleType.power) {
    checkArgs(exponent != 0, 'exponent must not be zero');
  }
}
