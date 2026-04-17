import 'dart:async';

import 'package:graviz/graviz.dart';

/// aggregate 聚合统计
/// [fields] [operations] [asFields] 这三个数组元素一一对应
/// 解释为:对某个字段 field 进行某种统计操作 operation 结果存储在某个字段上 as
class AggregateTransform extends GeneralDataTransform {
  // 统计字段集
  final List<String> fields;

  // 统计操作集
  final List<AggregateOp> operations;

  // 存储字段集
  final List<String> asFields;
  final List<String> groupBy;

  const AggregateTransform({
    required this.fields,
    required this.operations,
    required this.asFields,
    this.groupBy = const [],
  });

  @override
  FutureOr<List<Map<String, Object?>>> transform(List<Map<String, Object?>> input) {
    if (input.isEmpty || operations.isEmpty) {
      return input;
    }

    final grouped = DTransformUtil.groupRows(input, groupBy);
    final result = <Map<String, Object?>>[];
    for (final rows in grouped.values) {
      final output = <String, Object?>{};
      if (rows.isNotEmpty) {
        DTransformUtil.copyFields(rows.first, output, groupBy);
      }

      for (var i = 0; i < operations.length; i++) {
        final field = i < fields.length ? fields[i] : null;
        final operation = operations[i];
        final outputField = i < asFields.length ? asFields[i] : _defaultOutputField(operation, field);
        final values = field == null ? const <Object?>[] : rows.map((row) => row[field]).toList();
        output[outputField] = _aggregate(operation, values, rows.length);
      }

      result.add(output);
    }
    return result;
  }

  String _defaultOutputField(AggregateOp operation, String? field) {
    if (field == null || field.isEmpty) {
      return operation.name;
    }
    return '${operation}_$field';
  }

  Object? _aggregate(AggregateOp operation, List<Object?> values, int rowCount) {
    switch (operation) {
      case AggregateOp.count:
        return values.isEmpty ? rowCount : values.where((value) => value != null).length;
      case AggregateOp.max:
        return _max(values);
      case AggregateOp.min:
        return _min(values);
      case AggregateOp.mean:
        final numbers = DTransformUtil.numbersOf(values);
        if (numbers.isEmpty) return double.nan;
        return numbers.fold<double>(0, (sum, value) => sum + value) / numbers.length;
      case AggregateOp.median:
        return DTransformUtil.median(DTransformUtil.numbersOf(values));
      case AggregateOp.mode:
        return _mode(values);
      case AggregateOp.product:
        return _product(values);
      case AggregateOp.standardDeviation:
        return DTransformUtil.standardDeviation(DTransformUtil.numbersOf(values));
      case AggregateOp.sum:
      case AggregateOp.sumSimple:
        return DTransformUtil.numbersOf(values).fold<double>(0, (sum, value) => sum + value);
      case AggregateOp.variance:
        return DTransformUtil.variance(DTransformUtil.numbersOf(values));
    }
  }

  Object? _max(List<Object?> values) {
    Object? result;
    for (final value in values.where((value) => value != null)) {
      if (result == null || DTransformUtil.compareValues(result, value) < 0) {
        result = value;
      }
    }
    return result;
  }

  Object? _min(List<Object?> values) {
    Object? result;
    for (final value in values.where((value) => value != null)) {
      if (result == null || DTransformUtil.compareValues(result, value) > 0) {
        result = value;
      }
    }
    return result;
  }

  Object? _mode(List<Object?> values) {
    final counts = <Object?, int>{};
    Object? result;
    var maxCount = 0;
    for (final value in values.where((value) => value != null)) {
      final count = (counts[value] ?? 0) + 1;
      counts[value] = count;
      if (count > maxCount) {
        maxCount = count;
        result = value;
      }
    }
    return result;
  }

  Object _product(List<Object?> values) {
    final numbers = DTransformUtil.numbersOf(values);
    if (numbers.isEmpty) {
      return double.nan;
    }
    return numbers.fold<double>(1, (total, value) => total * value);
  }
}

enum AggregateOp { count, max, min, mean, median, mode, product, standardDeviation, sum, sumSimple, variance }
