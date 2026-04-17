import 'package:graviz_scale/graviz_scale.dart';

/// 输入和输出保持一致的恒等尺度
class Identity<I, O> extends Scale<I, O, I?> {
  O? unknown;
  int tickCount;

  TickMethod tickMethod;

  Identity({
    required super.domain,
    required super.range,
    this.unknown,
    this.tickCount = 5,
    this.tickMethod = TickMethods.wilkinsonExtended,
  });

  @override
  O? map(I x) => ScaleUtils.isValid(x) ? x as O : unknown;

  @override
  I? invert(O x) => ScaleUtils.isValid(x) ? x as I : unknown as I?;

  List<num> getTicks() {
    final a = domain.first;
    final b = domain.length > 1 ? domain[1] : null;
    if (a is! num || b is! num) return [];
    return tickMethod.ticks(a, b, tickCount);
  }

  @override
  ScaleType get scaleType => ScaleType.identity;
}
