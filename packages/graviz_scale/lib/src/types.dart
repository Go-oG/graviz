import 'package:d_util/d_util.dart';

typedef ScaleTransform = Object? Function(Object? x);

typedef ValueLerp<T> = T Function(T a, T b, double t);

typedef LabelFormatter = String Function(Object? value, TimeUnit unit);

/// 默认未知值哨兵对象
const Object defaultUnknown = Object();

class BreakOptions {
  final num start;
  final num end;
  final num gap;
  final String compress;

  const BreakOptions({
    required this.start,
    required this.end,
    this.gap = 0.03,
    this.compress = 'middle',
  });
}

/// 轴标签相对 tick 的对齐方式
enum LabelAlign { start, center }

enum ScaleType {
  band(isContinuous: false, isCategory: true),
  color(isContinuous: true, isCategory: false),
  constant(isContinuous: false, isCategory: false),
  diverging(isContinuous: true, isCategory: false),
  identity(isContinuous: false, isCategory: true),
  interpolated(isContinuous: true, isCategory: false),
  linear(isContinuous: true, isCategory: false),
  log(isContinuous: true, isCategory: false),
  power(isContinuous: true, isCategory: false),
  ordinal(isContinuous: false, isCategory: true),
  point(isContinuous: false, isCategory: true),
  quantile(isContinuous: true, isCategory: false),
  quantize(isContinuous: true, isCategory: false),
  sequential(isContinuous: true, isCategory: false),
  threshold(isContinuous: true, isCategory: false),
  time(isContinuous: true, isCategory: false);

  final bool isContinuous;
  final bool isCategory;

  const ScaleType({required this.isContinuous, required this.isCategory});
}
