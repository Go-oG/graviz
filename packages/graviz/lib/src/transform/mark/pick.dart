import 'package:graviz/graviz.dart';

/// 字段选择转换 -仅保留指定字段集合中的字段，空集合表示不处理
class PickMarkTransform extends MarkTransform {
  /// 需要保留的字段名集合
  late final Set<String> fields;

  PickMarkTransform([Iterable<String>? fields]) {
    if (fields == null) {
      this.fields = <String>{};
    } else {
      this.fields = Set.from(fields);
    }
  }

  @override
  List<Object?> get props => [fields];

  @override
  List<DataRow> onPreBuild(Context context, Mark mark, List<DataRow> input) {
    if (fields.isEmpty) {
      return input;
    }
    for (final row in input) {
      TransformUtil.keepDims(row, fields);
    }
    return input;
  }

  @override
  Set<Dim> get dataDimSets => const {};
}
