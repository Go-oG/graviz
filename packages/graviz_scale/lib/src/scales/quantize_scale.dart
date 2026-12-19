import 'package:graviz_scale/graviz_scale.dart';

/// 将连续数值区间均分为离散 range 的量化尺度
class QuantizeScale<Out> extends ThresholdScale<Out> {
  bool nice;
  int tickCount;
  List<num>? _sourceDomain;

  QuantizeScale({
    List<num>? domain,
    List<Out?>? range,
    super.unknown,
    this.nice = false,
    this.tickCount = 5,
    super.tickMethod = TickMethods.wilkinsonExtended,
    super.niceTickMethod = TickMethods.d3LinearNice,
  }) : super(
         domain: domain ?? [0, 1],
         range: range ?? <Out?>[if (0.5 is Out) 0.5 as Out],
       );

  @override
  void update({
    List<num>? domain,
    List<Out?>? range,
    Out? unknown,
    TickMethod? tickMethod,
    TickMethod? niceTickMethod,
    bool? nice,
    int? tickCount,
  }) {
    if (domain != null) {
      if (domain.length < 2) {
        throw ArgumentError.value(
          domain,
          'domain',
          'Expected at least two endpoints',
        );
      }
      _sourceDomain = null;
    }
    if (nice != null) this.nice = nice;
    if (tickCount != null) this.tickCount = tickCount;
    super.update(
      domain: domain,
      range: range,
      unknown: unknown,
      tickMethod: tickMethod,
      niceTickMethod: niceTickMethod,
    );
  }

  @override
  void rebuild() {
    if (domain.length < 2) {
      throw ArgumentError.value(
        domain,
        'domain',
        'Expected at least two endpoints',
      );
    }
    final source = _sourceDomain ??= domain;
    if (nice) {
      final bounds = niceTickMethod.ticks(source.first, source.last, tickCount);
      if (bounds.isEmpty) {
        throw StateError('niceTickMethod returned no endpoints');
      }
      setDomain([bounds.first, bounds.last]);
    } else if (!identical(source, domain)) {
      setDomain(source);
      _sourceDomain = domain;
    }
    final x0 = domain.first;
    final x1 = domain.last;
    n = range.isEmpty ? 0 : range.length - 1;
    thresholds = List<num>.generate(
      n,
      (i) => ((i + 1) * x1 - (i - n) * x0) / (n + 1),
    );
  }

  @override
  List<num> getTicks() =>
      tickMethod.ticks(domain.first, domain.last, tickCount);

  @override
  List<num?> invert(Out? y) =>
      invertInterval(y, lower: domain.first, upper: domain.last);

  @override
  ScaleType get scaleType => ScaleType.quantize;
}
