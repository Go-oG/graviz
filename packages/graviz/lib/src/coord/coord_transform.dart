import 'dart:math';

import 'package:graviz/graviz.dart';

abstract interface class CoordTransform {
  NormalizedOffset apply(CoordApi view, ScaleBinding xBinding, Normalized x, ScaleBinding yBinding, Normalized y);

  NormalizedOffset invert(CoordApi view, ScaleBinding xBinding, Normalized x, ScaleBinding yBinding, Normalized y);
}

class CompositeCoordTransform implements CoordTransform {
  final List<CoordTransform> transforms;

  const CompositeCoordTransform(this.transforms);

  @override
  NormalizedOffset apply(CoordApi view, ScaleBinding xBinding, Normalized x, ScaleBinding yBinding, Normalized y) {
    var p = NormalizedOffset(x, y);
    for (final t in transforms) {
      p = t.apply(view, xBinding, p.dx, yBinding, p.dy);
    }
    return p;
  }

  @override
  NormalizedOffset invert(CoordApi view, ScaleBinding xBinding, Normalized x, ScaleBinding yBinding, Normalized y) {
    var p = NormalizedOffset(x, y);
    for (final t in transforms.reversed) {
      p = t.invert(view, xBinding, p.dx, yBinding, p.dy);
    }
    return p;
  }
}

class FisheyeScale {
  double focus;
  double radius;
  double distortion;

  FisheyeScale({this.focus = 0.5, this.radius = 0.25, this.distortion = 2.0}) {
    radius = radius.isNaN ? 0.25 : radius;
    distortion = distortion.isNaN ? 2.0 : distortion;
  }

  static double _sign(double x) => x < 0 ? -1.0 : 1.0;

  Normalized _norm(double v) {
    return Normalized(v);
  }

  bool get isIdentity {
    return distortion <= 0 || radius <= 0 || radius.isNaN || radius.isInfinite;
  }

  /// 局部鱼眼：
  /// - focus 为中心
  /// - radius 为作用半径
  /// - radius 外保持不变
  /// - radius 内按一维径向公式放大
  ///   t = dist / radius, 0..1
  ///   scale = (d + 1) / (d + t)
  ///   res = focus + sign(v - focus) * dist * scale
  ///
  /// - dist == 0 时不变
  /// - dist >= radius 时不变
  /// - 中心附近被放大
  Normalized apply(double v) {
    if (isIdentity) return _norm(v);

    final norm = v;
    final f = focus;
    final dist = (norm - f).abs();

    if (dist == 0.0) return _norm(norm);
    if (dist >= radius) return _norm(norm);

    final t = dist / radius; // 0..1
    final scale = (distortion + 1.0) / (distortion + t);
    final res = f + _sign(norm - f) * dist * scale;
    return _norm(res);
  }

  ///
  /// 已知：
  ///   yDist = dist * (d + 1) / (d + dist/r)
  ///
  /// 设：
  ///   A = d + 1
  ///   yDist = 输出点到 focus 的距离
  ///
  /// 则：
  ///   yDist * (d + dist/r) = dist * A
  ///   yDist * d = dist * (A - yDist/r)
  ///   dist = yDist * d / (A - yDist/r)
  ///
  /// 只对 radius 内部生效；外部保持 identity。
  double invert(double y) {
    if (isIdentity) {
      return y;
    }
    final target = y;
    final f = focus;
    final outDist = (target - f).abs();

    if (outDist == 0.0) return f;

    // 由于 radius 外 identity，超过可逆局部范围时直接保持 identity。
    // 注意：鱼眼放大后，radius 内部点可能被推到更远位置，但通常仍在 [0,1]。
    // 这里采用“若目标点离焦点已不在局部可解释区域，则近似按 identity 处理”。
    final maxMappedAtRadius = radius; // 边界点本身不变
    if (outDist >= maxMappedAtRadius) {
      return target;
    }

    final d = distortion;
    final A = d + 1.0;
    final denominator = A - (outDist / radius);

    if (denominator <= 1e-12) {
      return target;
    }

    final inDist = outDist * d / denominator;
    return f + _sign(target - f) * inDist;
  }

  void setFocus(double newFocus) {
    focus = newFocus;
  }
}

enum FisheyeMode { axis, radial }

class FisheyeTransform implements CoordTransform {
  final FisheyeScale fisheyeX;
  final FisheyeScale fisheyeY;
  final FisheyeMode mode;

  bool enable = true;

  FisheyeTransform({required this.fisheyeX, required this.fisheyeY, this.mode = FisheyeMode.axis, this.enable = true});

  @override
  NormalizedOffset apply(CoordApi view, ScaleBinding xBinding, Normalized x, ScaleBinding yBinding, Normalized y) {
    if (!enable) {
      return NormalizedOffset(x, y);
    }
    if (mode == FisheyeMode.axis) {
      return NormalizedOffset(fisheyeX.apply(x.value), fisheyeY.apply(y.value));
    }

    final fx = fisheyeX.focus;
    final fy = fisheyeY.focus;
    final dx = x.value - fx;
    final dy = y.value - fy;
    final r = sqrt(dx * dx + dy * dy);

    // radial 模式下取一个统一半径和统一 distortion
    final radius = min(fisheyeX.radius, fisheyeY.radius);
    final distortion = fisheyeX.distortion;

    if (radius <= 0 || radius.isNaN || radius.isInfinite || distortion <= 0) {
      return NormalizedOffset(x, y);
    }

    if (r == 0.0 || r >= radius) {
      return NormalizedOffset(x, y);
    }

    final t = r / radius;
    final scale = (distortion + 1.0) / (distortion + t);
    final nx = fx + dx * scale;
    final ny = fy + dy * scale;
    return NormalizedOffset.of(nx, ny);
  }

  @override
  NormalizedOffset invert(CoordApi view, ScaleBinding xBinding, Normalized x, ScaleBinding yBinding, Normalized y) {
    if (!enable) {
      return NormalizedOffset(x, y);
    }
    if (mode == FisheyeMode.axis) {
      return NormalizedOffset.of(fisheyeX.invert(x.value), fisheyeY.invert(y.value));
    }

    final fx = fisheyeX.focus;
    final fy = fisheyeY.focus;
    final dx = x.value - fx;
    final dy = y.value - fy;
    final outR = sqrt(dx * dx + dy * dy);

    final radius = min(fisheyeX.radius, fisheyeY.radius);
    final distortion = fisheyeX.distortion;

    if (radius <= 0 || radius.isNaN || radius.isInfinite || distortion <= 0) {
      return NormalizedOffset(x, y);
    }

    if (outR == 0.0 || outR >= radius) {
      return NormalizedOffset(x, y);
    }

    final d = distortion;
    final A = d + 1.0;
    final denominator = A - (outR / radius);

    if (denominator <= 1e-12) {
      return NormalizedOffset(x, y);
    }

    final inR = outR * d / denominator;
    final ratio = inR / outR;
    final nx = fx + dx * ratio;
    final ny = fy + dy * ratio;
    return NormalizedOffset.of(nx, ny);
  }
}

class FlipXTransform implements CoordTransform {
  final Encoder? targetEncoder;

  const FlipXTransform({this.targetEncoder});

  bool _match(ScaleBinding xBinding) {
    final encoder = xBinding.encoder;
    return targetEncoder == null || identical(targetEncoder, encoder) || targetEncoder == encoder;
  }

  @override
  NormalizedOffset apply(CoordApi view, ScaleBinding xBinding, Normalized x, ScaleBinding yBinding, Normalized y) {
    if (_match(xBinding)) {
      return NormalizedOffset.of(1.0 - x.value, y.value);
    }
    return NormalizedOffset(x, y);
  }

  @override
  NormalizedOffset invert(CoordApi view, ScaleBinding xBinding, Normalized x, ScaleBinding yBinding, Normalized y) {
    // flip 是自反变换：inverse == self
    return apply(view, xBinding, x, yBinding, y);
  }
}

class FlipYTransform implements CoordTransform {
  final Encoder? targetEncoder;

  const FlipYTransform({this.targetEncoder});

  bool _match(ScaleBinding yBinding) {
    final encoder = yBinding.encoder;
    return targetEncoder == null || identical(targetEncoder, encoder) || targetEncoder == encoder;
  }

  @override
  NormalizedOffset apply(CoordApi view, ScaleBinding xBinding, Normalized x, ScaleBinding yBinding, Normalized y) {
    if (_match(yBinding)) {
      return NormalizedOffset.of(x.value, 1.0 - y.value);
    }
    return NormalizedOffset(x, y);
  }

  @override
  NormalizedOffset invert(CoordApi view, ScaleBinding xBinding, Normalized x, ScaleBinding yBinding, Normalized y) {
    return apply(view, xBinding, x, yBinding, y);
  }
}

class FlipBothTransform implements CoordTransform {
  final Encoder? targetXEncoder;
  final Encoder? targetYEncoder;

  const FlipBothTransform({this.targetXEncoder, this.targetYEncoder});

  bool _matchX(ScaleBinding xBinding) {
    final encoder = xBinding.encoder;
    return targetXEncoder == null || identical(targetXEncoder, encoder) || targetXEncoder == encoder;
  }

  bool _matchY(ScaleBinding yBinding) {
    final encoder = yBinding.encoder;
    return targetYEncoder == null || identical(targetYEncoder, encoder) || targetYEncoder == encoder;
  }

  @override
  NormalizedOffset apply(CoordApi view, ScaleBinding xBinding, Normalized x, ScaleBinding yBinding, Normalized y) {
    final dx = _matchX(xBinding) ? 1.0 - x.value : x.value;
    final dy = _matchY(yBinding) ? 1.0 - y.value : y.value;
    return NormalizedOffset.of(dx, dy);
  }

  @override
  NormalizedOffset invert(CoordApi view, ScaleBinding xBinding, Normalized x, ScaleBinding yBinding, Normalized y) {
    return apply(view, xBinding, x, yBinding, y);
  }
}

class RotateTransform implements CoordTransform {
  final Angle angle;

  const RotateTransform(this.angle);

  @override
  NormalizedOffset apply(CoordApi view, ScaleBinding xBinding, Normalized x, ScaleBinding yBinding, Normalized y) {
    final dx = x.value - 0.5;
    final dy = y.value - 0.5;
    final cosA = angle.cos;
    final sinA = angle.sin;

    final nx = 0.5 + dx * cosA - dy * sinA;
    final ny = 0.5 + dx * sinA + dy * cosA;
    return NormalizedOffset.of(nx, ny);
  }

  @override
  NormalizedOffset invert(CoordApi view, ScaleBinding xBinding, Normalized x, ScaleBinding yBinding, Normalized y) {
    // 逆旋转 = 旋转 -angle
    final dx = x.value - 0.5;
    final dy = y.value - 0.5;
    final cosA = angle.cos;
    final sinA = angle.sin;

    final nx = 0.5 + dx * cosA + dy * sinA;
    final ny = 0.5 - dx * sinA + dy * cosA;
    return NormalizedOffset.of(nx, ny);
  }
}

class FlipBandScaleYTransform implements CoordTransform {
  const FlipBandScaleYTransform();

  @override
  NormalizedOffset apply(CoordApi view, ScaleBinding xBinding, Normalized x, ScaleBinding yBinding, Normalized y) {
    final scale = view.context.scaleManager.getBy(yBinding);
    if (scale == null || !scale.scaleType.isContinuous) {
      return NormalizedOffset(x, y);
    }
    return NormalizedOffset.of(x.value, 1.0 - y.value);
  }

  @override
  NormalizedOffset invert(CoordApi view, ScaleBinding xBinding, Normalized x, ScaleBinding yBinding, Normalized y) {
    final scale = view.context.scaleManager.getBy(yBinding);
    if (scale == null || !scale.scaleType.isContinuous) {
      return NormalizedOffset(x, y);
    }
    return apply(view, xBinding, x, yBinding, y);
  }
}

class FlipContinuousVisualYTransform implements CoordTransform {
  const FlipContinuousVisualYTransform();

  bool _shouldFlip(CoordApi view, ScaleBinding binding) {
    if (view.visualAxisOfBinding(binding) != AxisDim.y) {
      return false;
    }
    final scale = view.context.scaleManager.getBy(binding);
    return scale?.scaleType.isContinuous == true;
  }

  @override
  NormalizedOffset apply(CoordApi view, ScaleBinding xBinding, Normalized x, ScaleBinding yBinding, Normalized y) {
    final dx = _shouldFlip(view, xBinding) ? 1.0 - x.value : x.value;
    final dy = _shouldFlip(view, yBinding) ? 1.0 - y.value : y.value;
    return NormalizedOffset.of(dx, dy);
  }

  @override
  NormalizedOffset invert(CoordApi view, ScaleBinding xBinding, Normalized x, ScaleBinding yBinding, Normalized y) {
    return apply(view, xBinding, x, yBinding, y);
  }
}
