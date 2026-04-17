import 'dart:async';

import 'package:graviz/graviz.dart';

class ImputeTransform extends GeneralDataTransform {
  final String field;
  final List<String> groupBy;
  final Object? Function() method;

  const ImputeTransform({required this.field, required this.groupBy, required this.method});

  @override
  FutureOr<List<Map<String, Object?>>> transform(List<Map<String, Object?>> input) {
    if (input.isEmpty) {
      return input;
    }

    final groups = DTransformUtil.groupRows(input, groupBy);
    for (final rows in groups.values) {
      Object? fillValue;
      var hasFillValue = false;
      for (final row in rows) {
        if (!_isMissing(row[field])) {
          continue;
        }
        if (!hasFillValue) {
          fillValue = method();
          hasFillValue = true;
        }
        row[field] = fillValue;
      }
    }
    return input;
  }

  bool _isMissing(Object? value) {
    if (value == null) {
      return true;
    }
    if (value is num) {
      return value.isNaN;
    }
    return false;
  }
}
