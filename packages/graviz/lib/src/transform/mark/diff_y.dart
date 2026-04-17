import 'package:graviz/graviz.dart';

/// Y 差值辅助转换
/// 在每个分组内为每条数据计算用于对比的 y1，取当前值与组内其它最大值的较小者
class DiffYTransform extends MarkTransform {
  final List<Dim> groupBy;

  const DiffYTransform({this.groupBy = const [Dim.x]});

  @override
  List<DataRow> onPreBuild(context, mark, List<DataRow> input) {
    if (input.isEmpty) return const [];

    final groups = <String, List<_DiffYItem>>{};
    for (final row in input) {
      final y = TransformUtil.readNumber(row, Dim.y);
      if (y == null) continue;
      final key = TransformUtil.groupKeyOfRow(row, groupBy);
      groups.putIfAbsent(key, () => <_DiffYItem>[]).add(_DiffYItem(row, y));
    }

    for (final group in groups.values) {
      _applyDiffY(group);
    }
    return input;
  }

  @override
  List<Object?> get props => [groupBy];

  @override
  Set<Dim> get dataDimSets => Set.unmodifiable(groupBy);
}

final class _DiffYItem {
  final DataRow row;
  final num y;

  const _DiffYItem(this.row, this.y);
}

void _applyDiffY(List<_DiffYItem> group) {
  if (group.isEmpty) return;

  num max = double.negativeInfinity;
  num secondMax = double.negativeInfinity;
  int maxCount = 0;

  for (final item in group) {
    final y = item.y;
    if (y > max) {
      secondMax = max;
      max = y;
      maxCount = 1;
    } else if (y == max) {
      maxCount++;
    } else if (y > secondMax) {
      secondMax = y;
    }
  }

  for (final item in group) {
    final otherMax = item.y == max && maxCount == 1 ? secondMax : max;
    item.row.set(Dim.y1, item.y > otherMax ? otherMax : item.y);
  }
}
