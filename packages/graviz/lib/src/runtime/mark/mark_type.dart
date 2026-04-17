///标识Mark的类型，它很重要
final class MarkType {
  final String name;

  ///图形维度 最大 2 未知 -1
  final int dimension;

  ///期望基线是否从0 开始显示
  /// 一般 Interval 和 area 图形表示相对基线的长度或面积，因此主位置轴默认从 0 开始
  final bool baseLineBegin0;

  ///标识生成的图形是否为复合型图形
  ///复合型图形是指由多个数据点构成一个[ElementGroup]的
  final bool isCompositeElement;

  const MarkType(
    this.name,
    this.dimension, {
    this.baseLineBegin0 = false,
    this.isCompositeElement = false,
  });

  static const area = MarkType("area", 1, baseLineBegin0: true, isCompositeElement: true);
  static const box = MarkType("box", 2);
  static const calendar = MarkType("calendar", 2);
  static const cell = MarkType("cell", 2);
  static const density = MarkType("density", 2);
  static const graph = MarkType("graph", 1);
  static const interval = MarkType("interval", 2, baseLineBegin0: true);
  static const line = MarkType("line", 1, isCompositeElement: true);
  static const link = MarkType("link", 1, isCompositeElement: true);
  static const path = MarkType("path", 1, isCompositeElement: true);
  static const point = MarkType("point", 1);
  static const polygon = MarkType("polygon", 1);
  static const rect = MarkType("rect", 2);
  static const tree = MarkType("tree", 1);
  static const treemap = MarkType("treemap", 2);
  static const aggregate = MarkType("aggregate", -1);
  static const text = MarkType("text", -1);
  static const shape = MarkType("shape", -1);
  static const custom = MarkType("custom", -1);

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is MarkType &&
            runtimeType == other.runtimeType &&
            name == other.name;
  }

  @override
  int get hashCode => Object.hash(runtimeType, name);
}
