import 'dart:async';

import 'package:graviz/graviz.dart';

class FillRowTransform extends GeneralDataTransform {
  final List<String> groupBy;
  final List<String> orderBy;
  final bool fillByGroup;

  const FillRowTransform({required this.groupBy, required this.orderBy, required this.fillByGroup});

  @override
  FutureOr<List<Map<String, Object?>>> transform(List<Map<String, Object?>> input) {
    if (input.isEmpty || orderBy.isEmpty) {
      return input;
    }

    final result = input.map((row) => Map<String, Object?>.from(row)).toList();
    final groups = DTransformUtil.groupRows(result, groupBy);
    if (groups.isEmpty) {
      return result;
    }

    var referenceGroup = groups.values.first;
    for (final group in groups.values.skip(1)) {
      if (group.length > referenceGroup.length) {
        referenceGroup = group;
      }
    }

    final reference = _OrderReference(referenceGroup, orderBy);
    if (!fillByGroup) {
      _fillReferenceByAllOrderKeys(result, referenceGroup, reference);
    }

    final maxLength = referenceGroup.length;
    for (final group in groups.values) {
      if (identical(group, referenceGroup) || group.length >= maxLength || group.isEmpty) {
        continue;
      }
      _fillGroup(result, group, reference, maxLength);
    }
    result.sort((a, b) => DTransformUtil.compareRows(a, b, [...groupBy, ...orderBy]));
    return result;
  }

  void _fillReferenceByAllOrderKeys(
    List<Map<String, Object?>> result,
    List<Map<String, Object?>> referenceGroup,
    _OrderReference reference,
  ) {
    final first = referenceGroup.first;
    final allOrderRows = <String, Map<String, Object?>>{};
    for (final row in result) {
      final key = DTransformUtil.groupKey(row, orderBy);
      allOrderRows.putIfAbsent(key, () => row);
    }

    for (final entry in allOrderRows.entries) {
      if (reference.rowByKey.containsKey(entry.key)) {
        continue;
      }
      final row = _createFilledRow(first, entry.value);
      result.add(row);
      referenceGroup.add(row);
      reference.add(row);
    }
  }

  void _fillGroup(
    List<Map<String, Object?>> result,
    List<Map<String, Object?>> group,
    _OrderReference reference,
    int maxLength,
  ) {
    final first = group.first;
    final orderKeys = group.map((row) => DTransformUtil.groupKey(row, orderBy)).toList();
    var filledCount = 0;
    for (final key in reference.keys) {
      if (orderKeys.contains(key)) {
        continue;
      }
      if (filledCount >= maxLength - group.length) {
        return;
      }
      final referenceRow = reference.rowByKey[key];
      if (referenceRow == null) {
        continue;
      }
      final row = _createFilledRow(first, referenceRow);
      result.add(row);
      group.add(row);
      filledCount++;
    }
  }

  Map<String, Object?> _createFilledRow(Map<String, Object?> groupRow, Map<String, Object?> orderRow) {
    final row = <String, Object?>{};
    DTransformUtil.copyFields(groupRow, row, groupBy);
    DTransformUtil.copyFields(orderRow, row, orderBy);
    return row;
  }
}

final class _OrderReference {
  final List<String> orderBy;
  final List<String> keys = [];
  final Map<String, Map<String, Object?>> rowByKey = {};

  _OrderReference(List<Map<String, Object?>> rows, this.orderBy) {
    for (final row in rows) {
      add(row);
    }
  }

  void add(Map<String, Object?> row) {
    final key = DTransformUtil.groupKey(row, orderBy);
    if (!rowByKey.containsKey(key)) {
      keys.add(key);
      rowByKey[key] = row;
    }
  }
}
