import 'dart:collection';

import 'package:graviz/graviz.dart';

/// 路径上的局部样式范围
final class PathStyleRange {
  /// 样式范围在整条路径上的起始长度偏移
  final double start;

  /// 样式范围在整条路径上的结束长度偏移
  final double end;

  /// 当前范围使用的绘制样式
  final PaintStyle style;

  const PathStyleRange({required this.start, required this.end, required this.style});

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is PathStyleRange && start == other.start && end == other.end && style == other.style;
  }

  @override
  int get hashCode => Object.hash(start, end, style);
}

/// 为路径提供按长度范围覆盖样式的能力
mixin RangeStyleMixin {
  /// 当前保存的局部样式范围列表
  final List<PathStyleRange> _styles = <PathStyleRange>[];

  late final List<PathStyleRange> _stylesView = UnmodifiableListView(_styles);

  /// 当前局部样式范围列表
  ///
  /// 区间重叠时按列表顺序覆盖，后添加的样式优先。
  List<PathStyleRange> get rangeStyles => _stylesView;

  void clearStyles() => _styles.clear();

  void setStyles(List<PathStyleRange> ranges) {
    _styles.clear();
    for (final range in ranges) {
      _validateRange(range);
      _styles.add(range);
    }
  }

  void addStyle(PathStyleRange range) {
    _validateRange(range);
    _styles.add(range);
  }

  static void _validateRange(PathStyleRange range) {
    if (!range.start.isFinite || !range.end.isFinite) {
      throw ArgumentError.value(range, "range", "range start/end must be finite");
    }
  }

  /// 按路径片段索引追加局部样式范围
  void addStyle2({required int startIndex, required int endIndex, required PaintStyle style});
}
