import 'dart:async';

import 'package:graviz/graviz.dart';

/// 数据折叠转换
/// 将一行中的多个字段展开成多行 key/value 结构
/// 它会新增数据
class FoldTransform extends GeneralDataTransform {
  /// 需要展开的字段
  final Set<String> fields;

  /// 展开后的字段名
  final String key;

  /// 展开后保存原字段值的字段名
  final String value;

  /// 需要保留的字段集
  /// 如果为空则保留除 fields 以外的全部字段
  final List<String> retains;

  const FoldTransform(this.fields, {this.key = "key", this.value = 'value', this.retains = const []});

  @override
  FutureOr<List<Map<String, Object?>>> transform(List<Map<String, Object?>> input) {
    final List<Map<String, Object?>> output = [];
    for (final row in input) {
      final Map<String, Object?> retainFields = {};
      if (retains.isNotEmpty) {
        for (final f in retains) {
          if (row.containsKey(f)) {
            retainFields[f] = row[f];
          }
        }
      } else {
        for (final entry in row.entries) {
          if (!fields.contains(entry.key)) {
            retainFields[entry.key] = entry.value;
          }
        }
      }

      for (final f in fields) {
        if (!row.containsKey(f)) continue;
        final newRow = <String, Object?>{
          ...retainFields,
          key: f,
          value: row[f],
        };
        output.add(newRow);
      }
    }
    return output;
  }
}
