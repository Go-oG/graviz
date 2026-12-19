import 'package:graviz_scale/graviz_scale.dart';

//D3 线性 tick
class D3LinearTickMethod implements TickMethod {
  const D3LinearTickMethod();

  /// [start] 为线性范围起始值
  /// [stop] 为线性范围结束值
  /// [count] 为期望 tick 数量，默认 5
  /// [options] 为 D3 线性 tick 配置
  @override
  List<num> ticks(num start, num stop, [int? count = 5, TickOption? options]) {
    final c = count ?? 5;
    final linearOptions = options is D3LinearTickOptions ? options : null;
    if (start == stop && c > 0) return [start];
    final reverse = stop < start;
    if (reverse) {
      final t = start;
      start = stop;
      stop = t;
    }
    var step = TickSteps.tickIncrement(start, stop, c);
    if (step == 0 || !step.isFinite) return [];
    late List<num> ticks;
    if (step > 0) {
      start = (start / step).ceil();
      stop = (stop / step).floor();
      final n = (stop - start + 1).ceil();
      ticks = List<num>.generate(n, (i) => (start + i) * step);
    } else {
      step = -step;
      start = (start * step).ceil();
      stop = (stop * step).floor();
      final n = (stop - start + 1).ceil();
      ticks = List<num>.generate(n, (i) => (start + i) / step);
    }
    final result = insertBreaksToTicks(ticks, linearOptions?.breaks);
    return reverse ? result.reversed.toList() : result;
  }
}

///D3 线性 nice domain
class D3LinearNiceTickMethod implements TickMethod {
  const D3LinearNiceTickMethod();

  /// [min] 为原始范围最小端点，会通过 [asNum] 转为数值
  /// [max] 为原始范围最大端点，会通过 [asNum] 转为数值
  /// [count] 为期望 tick 数量，默认 5
  /// [options] 当前未使用，保留给统一接口
  @override
  List<num> ticks(
    Object min,
    Object max, [
    int? count = 5,
    TickOption? options,
  ]) {
    final d = [asNum(min), asNum(max)];
    var i0 = 0;
    var i1 = d.length - 1;
    var start = d[i0];
    var stop = d[i1];
    if (stop < start) {
      final t = start;
      start = stop;
      stop = t;
      i0 = 1;
      i1 = 0;
    }
    var step = TickSteps.tickIncrement(start, stop, count ?? 5);
    if (step > 0) {
      start = (start / step).floor() * step;
      stop = (stop / step).ceil() * step;
      step = TickSteps.tickIncrement(start, stop, count ?? 5);
    } else if (step < 0) {
      start = (start * step).ceil() / step;
      stop = (stop * step).floor() / step;
      step = TickSteps.tickIncrement(start, stop, count ?? 5);
    }
    if (step > 0) {
      d[i0] = (start / step).floor() * step;
      d[i1] = (stop / step).ceil() * step;
    } else if (step < 0) {
      d[i0] = (start * step).ceil() / step;
      d[i1] = (stop * step).floor() / step;
    }
    return d;
  }
}

/// 将断轴边界插入 tick 并移除断轴内部 tick
List<num> insertBreaksToTicks(List<num> ticks, [List<BreakOptions>? breaks]) {
  if (breaks == null || breaks.isEmpty) return ticks;
  final edgePoints = <num>[...ticks];
  for (final b in breaks) {
    edgePoints.addAll([b.start, b.end]);
  }
  final unique = edgePoints.toSet().toList()..sort();
  final filtered = unique.where((tick) {
    return !breaks.any((b) => tick > b.start && tick < b.end);
  }).toList();
  return filtered.isNotEmpty ? filtered : ticks;
}

/// D3 线性 tick 配置
class D3LinearTickOptions implements TickOption {
  /// 断轴配置，会把断轴边界插入 tick 并过滤断轴内部 tick
  final List<BreakOptions> breaks;

  const D3LinearTickOptions({this.breaks = const []});
}
