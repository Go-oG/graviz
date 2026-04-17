import 'package:graviz_scale/graviz_scale.dart';

/// 将连续数值区间均分为离散 range 的量化尺度
class QuantizeScale<Out> extends ThresholdScale<Out> {
  bool nice;
  int tickCount;

  QuantizeScale({
    List<num>? domain,
    List<Out?>? range,
    super.unknown,
    this.nice = false,
    this.tickCount = 5,
    super.tickMethod = TickMethods.wilkinsonExtended,
  }) : super(domain: domain ?? [0, 1], range: List<Out?>.from(range ?? const [0.5]));

  @override
  void rebuild() {
    if (nice) {
      domain = TickMethods.d3LinearNice.ticks(domain.first, domain.last, tickCount).cast<num>();
    }
    final x0 = domain.first;
    final x1 = domain.last;
    n = range.length - 1;
    thresholds = List<num>.generate(n, (i) => ((i + 1) * x1 - (i - n) * x0) / (n + 1));
  }

  @override
  List<num> getTicks() => tickMethod.ticks(domain.first, domain.last, tickCount);

  @override
  List<num?> invert(Out? y) {
    final res = super.invert(y);
    return res[0] == null && res[1] == null ? res : [res[0] ?? domain.first, res[1] ?? domain.last];
  }

  @override
  ScaleType get scaleType => ScaleType.quantize;
}
