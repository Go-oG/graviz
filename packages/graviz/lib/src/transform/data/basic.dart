import 'dart:async';

import 'package:graviz/graviz.dart';

/// 数据子集转换,按索引范围截取数据，并可进一步只保留指定字段
///
class SubSetTransform<T> implements DataTransform<T> {
  /// 截取起始索引，包含该位置
  final int startIndex;

  /// 截取结束索引，包含该位置；小于等于 0 时默认到数据末尾
  final int endIndex;

  const SubSetTransform(this.startIndex, [this.endIndex = -1]);

  @override
  FutureOr<List<T>> transform(List<T> input) {
    final resolvedEnd = endIndex <= 0 ? input.length : endIndex + 1;
    return input.safeSublist(startIndex, resolvedEnd);
  }
}

class SliceTransform<T> implements DataTransform<T> {
  final int slice;

  const SliceTransform(this.slice);

  @override
  FutureOr<List<T>> transform(List<T> input) {
    if (slice < 0 || slice >= input.length) {
      return input;
    }
    return input.slice(0, slice);
  }
}

class PickTransform implements GeneralDataTransform {
  /// 需要保留的字段名集合
  late final Set<String> fields;

  PickTransform([Iterable<String>? fields]) {
    if (fields == null) {
      this.fields = <String>{};
    } else {
      this.fields = Set.from(fields);
    }
  }

  @override
  FutureOr<List<Map<String, dynamic>>> transform(List<Map<String, dynamic>> input) {
    if (fields.isEmpty) {
      return input;
    }
    for (final row in input) {
      DTransformUtil.keepFields(row, fields);
    }
    return input;
  }
}

class FilterTransform<T> implements DataTransform<T> {
  final bool Function(T data) where;

  const FilterTransform(this.where);

  @override
  FutureOr<List<T>> transform(List<T> input) {
    return input.where(where).toList();
  }
}

class MapTransform extends GeneralDataTransform {
  final Map<String, dynamic> Function(Map<String, dynamic> value) mapFun;

  const MapTransform(this.mapFun);

  @override
  FutureOr<List<Map<String, dynamic>>> transform(List<Map<String, dynamic>> input) {
    List<Map<String, dynamic>> list = [];
    for (var ele in input) {
      list.add(mapFun.call(ele));
    }
    return list;
  }
}

class SortTransform<T> implements DataTransform<T> {
  final Comparator<T> sort;

  const SortTransform(this.sort);

  @override
  FutureOr<List<T>> transform(List<T> input) {
    input.sort(sort);
    return input;
  }
}

/// 字段重命名转换
/// 按照字段映射表将输入数据中的字段名替换为新字段名
class RenameTransform extends GeneralDataTransform {
  final Map<String, String> fieldMap;

  const RenameTransform(this.fieldMap);

  @override
  FutureOr<List<Map<String, Object?>>> transform(List<Map<String, Object?>> input) {
    if (fieldMap.isEmpty) {
      return input;
    }
    for (var row in input) {
      for (var entry in fieldMap.entries) {
        if (!row.containsKey(entry.key)) {
          continue;
        }
        final value = row.remove(entry.key);
        row[entry.value] = value;
      }
    }
    return input;
  }
}

class ReverseTransform<T> implements DataTransform<T> {
  @override
  FutureOr<List<T>> transform(List<T> input) {
    return input.reversed.toList();
  }
}
