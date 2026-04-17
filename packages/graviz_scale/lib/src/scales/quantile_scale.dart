import 'package:graviz_scale/graviz_scale.dart';

/// 根据输入分布计算阈值的分位尺度
class QuantileScale<Out> extends ThresholdScale<Out> {
  int tickCount;

  QuantileScale({
    List<num>? domain,
    List<Out?>? range,
    super.unknown,
    this.tickCount = 5,
    super.tickMethod = TickMethods.wilkinsonExtended,
  }) : super(domain: domain ?? [], range: range ?? []);

  @override
  void rebuild() {
    n = range.length - 1;
    thresholds = createQuartile(domain, n + 1, false);
  }

  @override
  List<num?> invert(Out? y) {
    final res = super.invert(y);
    return res[0] == null && res[1] == null ? res : [res[0] ?? domain.first, res[1] ?? domain.last];
  }

  @override
  List<num> getTicks() => domain.isEmpty ? const [] : tickMethod.ticks(domain.first, domain.last, tickCount);

  @override
  ScaleType get scaleType => ScaleType.quantile;
}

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
  final numberArr = List<num>.from(arr);
  if (!isSorted) numberArr.sort();
  final tmp = <num>[];
  for (var i = 1; i < n; i += 1) {
    final q = _quantileSorted(numberArr, i / n);
    if (q != null) tmp.add(q);
  }
  return tmp;
}
