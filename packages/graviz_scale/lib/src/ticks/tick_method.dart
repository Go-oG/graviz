import 'd3_linear.dart';
import 'd3_log.dart';
import 'r_pretty.dart';
import 'nice_tick.dart';
import 'wilkinson_extended.dart';

/// 生成数值 tick 值的统一接口
abstract interface class TickMethod {
  const TickMethod();

  /// [start] 为 tick 生成范围的起始值
  /// [stop] 为 tick 生成范围的结束值，允许小于 [start]，具体顺序由实现决定
  /// [count] 为期望生成的 tick 数量，实现会尽量贴近期望值，但不保证严格相等
  /// [options] 为算法相关配置，不同 tick 方法会读取对应的 [TickOption] 子类型
  /// 返回值为按实现规则生成的数值 tick 列表
  List<num> ticks(num start, num stop, [int? count, TickOption? options]);
}

/// tick 方法配置对象的基类
abstract interface class TickOption {
  const TickOption();
}

abstract final class TickMethods {
  static const TickMethod d3Ticks = D3LinearTickMethod();
  static const TickMethod d3LinearNice = D3LinearNiceTickMethod();
  static const TickMethod linearNice = LinearNiceTickMethod();
  static const TickMethod logNice = LogNiceTickMethod();
  static TickMethod powNice(double exponent) =>
      PowNiceTickMethod(exponent: exponent);
  static const TickMethod rPretty = RPrettyTickMethod();
  static const TickMethod wilkinsonExtended = WilkinsonTickMethod();
  static const TickMethod d3Log = D3LogTickMethod();
  static const TickMethod d3LogNice = D3LogNiceTickMethod();
}
