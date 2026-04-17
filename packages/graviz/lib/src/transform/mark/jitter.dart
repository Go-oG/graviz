import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

typedef RandomFun = double Function(Datum datum, int seed);

/// X/Y 随机抖动转换
/// 在离散 band 内对 mark 的位置做随机偏移，用于减少点重叠
class JitterXYTransform extends MarkTransform {
  /// X 方向 band 内保留的边距比例，值越大可抖动区域越小
  final double paddingX;

  /// Y 方向 band 内保留的边距比例，值越大可抖动区域越小
  final double paddingY;

  /// 是否使用稳定随机
  /// true: 同一个 mark.id 每次得到同样的 jitter 结果
  /// false: 每次 transform 都重新随机
  final bool stable;

  /// 自定义随机数生成函数，返回值会被限制在 0 到 1 之间。
  final RandomFun? randomFun;

  final bool _enableX;
  final bool _enableY;

  const JitterXYTransform({
    this.paddingX = 0,
    this.paddingY = 0,
    this.stable = true,
    this.randomFun,
  }) : _enableX = true,
       _enableY = true;

  const JitterXYTransform._inner({
    this.paddingX = 0,
    this.paddingY = 0,
    this.stable = true,
    this.randomFun,
    bool enableX = true,
    bool enableY = true,
  }) : _enableX = enableX,
       _enableY = enableY;

  static final math.Random _random = math.Random();

  @override
  List<Object?> get props => [
    paddingX,
    paddingY,
    stable,
    randomFun,
    _enableX,
    _enableY,
  ];

  @override
  List<Datum> onPostScaled(
    Context context,
    Mark mark,
    List<Datum> input,
    TransformScope scope,
  ) {
    if (!_enableX && !_enableY) {
      return input;
    }

    for (final datum in input) {
      final xList = _enableX
          ? _jitterList(datum, isX: true, padding: paddingX, seed: 17)
          : null;
      final yList = _enableY
          ? _jitterList(datum, isX: false, padding: paddingY, seed: 29)
          : null;
      if (xList != null) datum.xList = xList;
      if (yList != null) datum.yList = yList;
    }
    return input;
  }

  List<DatumPosition>? _jitterList(
    Datum datum, {
    required bool isX,
    required double padding,
    required int seed,
  }) {
    final vp = isX
        ? TransformUtil.findBandX(datum)
        : TransformUtil.findBandY(datum);
    if (vp == null || vp.band == null) {
      return null;
    }

    final t = _randomValue(datum, seed);
    final pos = _jitterInBand(vp, padding, t);
    return [_copyPosition(vp, pos)];
  }

  double _jitterInBand(DatumPosition vp, double padding, double t) {
    final band = vp.band!;
    final start = band.start.value;
    final end = band.end.value;
    final width = end - start;
    if (width <= 0) {
      return vp.pos.value;
    }

    final usable = width * (1 - padding.clamp(0.0, 1.0));
    final offset = (width - usable) / 2;
    final left = start + offset;
    final right = end - offset;
    return lerpDouble(left, right, t)!;
  }

  DatumPosition _copyPosition(DatumPosition base, double value) {
    return DatumPosition(
      type: base.type,
      pos: Normalized(value),
      value: base.value,
    );
  }

  double _randomValue(Datum datum, int seed) {
    final custom = randomFun;
    if (custom != null) {
      final v = custom(datum, seed);
      return v.clamp(0.0, 1.0);
    }

    if (!stable) {
      return _random.nextDouble();
    }

    return _stableRandom(datum.id, seed);
  }

  double _stableRandom(String id, int seed) {
    const int fnvOffset = 0x811C9DC5;
    const int fnvPrime = 0x01000193;

    int hash = fnvOffset ^ seed;
    for (final codeUnit in id.codeUnits) {
      hash ^= codeUnit;
      hash = (hash * fnvPrime) & 0x7fffffff;
    }
    return (hash % 1000000) / 1000000.0;
  }

  @override
  Set<Dim> get dataDimSets => const {};
}

/// X 方向随机抖动转换 仅在 X band 内调整 mark 的 X 位置
class JitterXTransform extends JitterXYTransform {
  const JitterXTransform({
    super.paddingX = 0,
    super.stable = true,
    super.randomFun,
  }) : super._inner(enableX: true, enableY: false);
}

/// Y 方向随机抖动转换 仅在 Y band 内调整 mark 的 Y 位置
class JitterYTransform extends JitterXYTransform {
  const JitterYTransform({
    super.paddingY = 0,
    super.stable = true,
    super.randomFun,
  }) : super._inner(enableX: false, enableY: true);
}
