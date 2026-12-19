import 'package:graviz/graviz.dart';

final class MeasureSpec {
  final SpecMode mode;
  final double size;

  const MeasureSpec._(this.mode, this.size) : assert(size >= 0, 'MeasureSpec size must be non-negative');

  const MeasureSpec.atMost(double size) : this._(SpecMode.atMost, size);

  const MeasureSpec.unLimit(double size) : this._(SpecMode.unLimit, size);

  const MeasureSpec.exactly(double size) : this._(SpecMode.exactly, size);

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is MeasureSpec && runtimeType == other.runtimeType && mode == other.mode && size == other.size;
  }

  @override
  int get hashCode => Object.hash(mode, size);

  @override
  String toString() => 'MeasureSpec(${mode.name}, $size)';
}

enum SpecMode {
  atMost,
  unLimit,
  exactly;

  bool get isExactly {
    return this == SpecMode.exactly;
  }

  bool get isAtMost {
    return this == SpecMode.atMost;
  }

  bool get isUnLimit {
    return this == SpecMode.unLimit;
  }
}

class LayoutParams {
  static LayoutParams get none => LayoutParams.matchAll();
  SizeParams width;
  SizeParams height;
  Gravity gravity;
  double weight;
  double leftMargin;
  double topMargin;
  double rightMargin;
  double bottomMargin;
  double leftPadding;
  double topPadding;
  double rightPadding;
  double bottomPadding;

  LayoutParams(
    this.width,
    this.height, {
    this.weight = -1,
    this.gravity = Gravity.leftTop,
    this.leftMargin = 0,
    this.topMargin = 0,
    this.rightMargin = 0,
    this.bottomMargin = 0,
    this.leftPadding = 0,
    this.topPadding = 0,
    this.rightPadding = 0,
    this.bottomPadding = 0,
  });

  LayoutParams.matchAll({
    this.gravity = Gravity.leftTop,
    this.weight = -1,
    this.leftMargin = 0,
    this.topMargin = 0,
    this.rightMargin = 0,
    this.bottomMargin = 0,
    this.leftPadding = 0,
    this.topPadding = 0,
    this.rightPadding = 0,
    this.bottomPadding = 0,
  }) : width = const SizeParams.match(),
       height = const SizeParams.match();

  LayoutParams.wrapAll({
    this.gravity = Gravity.leftTop,
    this.weight = -1,
    this.leftMargin = 0,
    this.topMargin = 0,
    this.rightMargin = 0,
    this.bottomMargin = 0,
    this.leftPadding = 0,
    this.topPadding = 0,
    this.rightPadding = 0,
    this.bottomPadding = 0,
  }) : width = const SizeParams.wrap(),
       height = const SizeParams.wrap();

  double get hPadding {
    return leftPadding + rightPadding;
  }

  double get vPadding {
    return topPadding + bottomPadding;
  }

  double get hMargin {
    return leftMargin + rightMargin;
  }

  double get vMargin {
    return topMargin + bottomMargin;
  }
}

class SizeParams {
  static const wrapType = -2;
  static const matchType = -1;
  static const _exactly = 0;
  final Num size;
  final int _type;

  const SizeParams.wrap() : _type = wrapType, size = Num.zero;

  const SizeParams.match() : _type = matchType, size = Num.zero;

  SizeParams.exactly(double size) : _type = _exactly, size = Num.fixed(size < 0 || size.isNaN ? 0 : size);

  const SizeParams.of(this.size) : _type = _exactly;

  SizeParams.percent(double percent) : _type = _exactly, size = Num.percent(percent < 0 || percent.isNaN ? 0 : percent);

  bool get isWrap {
    return _type == wrapType;
  }

  bool get isMatch {
    return _type == matchType;
  }

  bool get isExactly {
    return _type == _exactly;
  }

  bool get isZeroExactly => isExactly && size.value == 0;

  double convert(double n) {
    if (isExactly) {
      final resolved = size.resolve(n);
      if (resolved.isNaN || resolved < 0) {
        return 0;
      }
      return resolved;
    }
    if (isWrap) {
      return 0;
    }
    return n.isNaN || n < 0 ? 0 : n;
  }

  SpecMode toSpecMode() {
    if (_type == wrapType) {
      return SpecMode.atMost;
    }
    return SpecMode.exactly;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is SizeParams && runtimeType == other.runtimeType && size == other.size && _type == other._type;
  }

  @override
  int get hashCode => Object.hash(runtimeType, size, _type);
}
