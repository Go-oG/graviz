import 'package:graviz_scale/graviz_scale.dart';

/// 根据输入分布计算阈值的分位尺度
class QuantileScale<Out> extends ThresholdScale<Out> {
  /// 仅扩展刻度范围，不改变分位数计算所使用的样本。
  bool nice;
  int tickCount;

  QuantileScale({
    List<num>? domain,
    List<Out?>? range,
    super.unknown,
    this.nice = false,
    this.tickCount = 5,
    super.tickMethod = TickMethods.wilkinsonExtended,
    super.niceTickMethod = TickMethods.d3LinearNice,
  }) : super(domain: _sortedSamples(domain ?? const []), range: range ?? []);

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
    if (nice != null) this.nice = nice;
    if (tickCount != null) this.tickCount = tickCount;
    super.update(
      domain: domain == null ? null : _sortedSamples(domain),
      range: range,
      unknown: unknown,
      tickMethod: tickMethod,
      niceTickMethod: niceTickMethod,
    );
  }

  @override
  void rebuild() {
    thresholds = createQuartile(domain, range.length, true);
    n = thresholds.length;
  }

  @override
  Out? map(num x) => domain.isEmpty ? unknown : super.map(x);

  @override
  List<num?> invert(Out? y) {
    if (domain.isEmpty) return [null, null];
    return invertInterval(y, lower: domain.first, upper: domain.last);
  }

  @override
  List<num> getTicks() {
    if (domain.isEmpty) return const [];
    final bounds = nice
        ? niceTickMethod.ticks(domain.first, domain.last, tickCount)
        : domain;
    if (bounds.isEmpty) return const [];
    return tickMethod.ticks(bounds.first, bounds.last, tickCount);
  }

  @override
  ScaleType get scaleType => ScaleType.quantile;
}

List<num> _sortedSamples(List<num> samples) =>
    samples.where((v) => v.isFinite).toList()..sort();

/// 在已排序数组中按百分位计算分位值
num? _quantileSorted(List<num> arr, num percentage) {
  if (arr.isEmpty) return null;
  if (arr.length < 2) return arr.last;
  final i = (arr.length - 1) * percentage;
  final i0 = i.floor();
  final v0 = arr[i0];
  final v1 = arr[i0 + 1];
  return v0 + (v1 - v0) * (i - i0);
}

/// 将数组切分为指定数量的分位阈值
List<num> createQuartile(List<num> arr, int n, [bool isSorted = false]) {
  final numberArr = isSorted ? arr : _sortedSamples(arr);
  final tmp = <num>[];
  for (var i = 1; i < n; i += 1) {
    final q = _quantileSorted(numberArr, i / n);
    if (q != null) tmp.add(q);
  }
  return tmp;
}
