import 'package:graviz/graviz.dart';

class SubSetMarkTransform extends MarkTransform {
  /// 截取起始索引，包含该位置
  final int startIndex;

  /// 截取结束索引，包含该位置；小于等于 0 时默认到数据末尾
  final int endIndex;

  /// 截取后需要保留的字段集合；为空表示保留全部字段
  final Set<String> keepFields;

  const SubSetMarkTransform(this.startIndex, [this.endIndex = -1, this.keepFields = const <String>{}]);

  @override
  List<Object?> get props => [startIndex, endIndex, keepFields];

  @override
  List<DataRow> onPreBuild(Context context, Mark mark, List<DataRow> input) {
    if (input.isEmpty) {
      return input;
    }
    if (startIndex <= 0 && endIndex <= 0 && keepFields.isEmpty) {
      return input;
    }
    final resolvedEnd = endIndex <= 0 ? input.length : endIndex + 1;
    final tmpList = input.safeSublist(startIndex, resolvedEnd);
    if (keepFields.isEmpty) {
      return tmpList;
    }

    for (final row in tmpList) {
      TransformUtil.keepDims(row, keepFields);
    }
    return tmpList;
  }

  @override
  Set<Dim> get dataDimSets => const {};
}
