import 'package:graviz_scale/graviz_scale.dart';

/// 始终返回固定 range 值的尺度
class ConstantScale extends TickScale<num, num, List<num>> {
  num? unknown;
  int tickCount;

  ConstantScale({
    super.domain = const [0, 1],
    super.range = const [0],
    this.unknown,
    this.tickCount = 5,
    super.tickMethod = TickMethods.d3Ticks,
    super.niceTickMethod = TickMethods.d3Ticks,
  });

  @override
  num? map(num _) => range.isNotEmpty ? range.first : unknown;

  @override
  List<num> invert(num x) => range.isNotEmpty && x == range.first ? domain : [];

  @override
  List<num> getTicks() {
    final a = domain.first;
    final b = domain.length > 1 ? domain[1] : null;
    if (b is! num) return [];
    return tickMethod.ticks(a, b, tickCount);
  }

  @override
  ScaleType get scaleType => ScaleType.constant;
}
