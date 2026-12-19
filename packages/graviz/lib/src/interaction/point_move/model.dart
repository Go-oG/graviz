import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

typedef PointMoveValue<D> = ({D data, Map<Object, double> edits});

typedef PointWriteMove<D> = void Function(Map<int, PointMoveValue<D>> next, double change);

/// 预览和提交共用同一套数值约束
/// 仅松手时执行行构造和组内重分配
final class PointMoveEditPlan<D> {
  final double base;
  final double factor;
  final double lower;
  final double upper;
  final PointWriteMove<D> write;

  PointMoveEditPlan(this.base, this.factor, this.lower, this.upper, this.write);

  double limit(double delta) => ((base + delta * factor).clamp(lower, upper) - base) / factor;

  double value(double delta) => base + delta * factor;
}

/// 拖动只记录可能受影响的行
/// 数据源被其他代码改动后，旧索引不再用于写入
final class PointMoveRows<D> {
  final DataProvider<D> provider;
  final int index;
  int? selectedRow;
  final Map<int, PointMoveValue<D>> original = {};
  final int _revision;

  PointMoveRows(this.provider, this.index) : _revision = provider.dataRevision {
    _snapshot(index);
  }

  void _snapshot(int i) => original[i] = (data: provider[i], edits: provider.editsAt(i));

  bool get current => _revision == provider.dataRevision;

  static PointMoveRows<T>? of<T>(Mark<T> mark, Datum datum) {
    var provider = mark.dataProvider;
    // 分面视图使用派生数据源，需要找到实际持有原始行的上游。
    while (provider is TransformDataProvider<dynamic, T>) {
      final source = provider.source;
      if (source is! DataProvider<T>) return null;
      provider = source;
    }
    final index = _indexOf(provider, datum);
    return index == null ? null : PointMoveRows(provider, index);
  }

  static int? _indexOf(DataProvider provider, Datum datum) {
    if (datum.rowData.rawData.length != 1) return null;
    final row = datum.origin;
    final index = datum.rowData.index;
    if (identical(provider, datum.mark.dataProvider) &&
        index >= 0 &&
        index < provider.length &&
        provider[index] == row) {
      return index;
    }
    // 聚合或复制后不能唯一对应到原始行时不猜测目标。
    int? match;
    for (var i = 0; i < provider.length; i++) {
      if (provider[i] != row) continue;
      if (match != null) return null;
      match = i;
    }
    return match;
  }

  void commit(Map<int, PointMoveValue<D>> next) {
    if (!current) return;
    void write() {
      for (final entry in next.entries) {
        final row = entry.value;
        if (!identical(provider[entry.key], row.data)) provider.setAt(entry.key, row.data);
        provider.setEditsAt(entry.key, row.edits);
      }
    }

    if (next.length == 1) {
      write();
    } else {
      provider.batch(write);
    }
  }

  PointMoveEditPlan<D>? writer(
    MarkView view,
    Datum datum,
    ScaleBinding binding,
    D Function(D, double)? update,
    double minValue,
    double maxValue,
  ) {
    final encoder = binding.encoder as FieldEncoder;
    final dim = encoder.dim;
    double? read(Datum item) {
      final source = item.mark.dataProvider;
      final i = item.rowData.index;
      if (i < 0 || i >= source.length || source[i] != item.origin) return null;
      final value = _unwrapEncoded(source.encodedValue(i, encoder));
      return value is num && value.isFinite ? value.toDouble() : null;
    }

    PointMoveValue<D> write(PointMoveValue<D> row, int rowIndex, double next) {
      final data = update == null ? _replaceValue(row.data, encoder, rowIndex, next) : update(row.data, next);
      if (data == null) {
        return (data: row.data, edits: {...row.edits, encoder.editKey: next});
      }
      final edits = row.edits.containsKey(encoder.editKey) ? (Map.of(row.edits)..remove(encoder.editKey)) : row.edits;
      return (data: data, edits: edits);
    }

    final value = read(datum);
    if (value == null) return null;
    final transforms = view.mark.transforms;
    final stack = transforms.whereType<StackMarkTransform>().where((t) => t.channel == dim).firstOrNull;
    final normalize = transforms.whereType<NormalizeMarkTransform>().where((t) => t.channel == dim).firstOrNull;
    final pie = view.coord is ThetaCoordView && view.coord.visualAxisOfBinding(binding) == AxisDim.angle;
    if (normalize == null && (!pie || stack == null)) {
      // 堆叠的端点是累计值，位移只加到所选行自己的原始值上
      return PointMoveEditPlan(value, 1, minValue, maxValue, (next, change) {
        if (change != 0) next[index] = write(next[index]!, datum.rowData.index, value + change);
      });
    }

    if (normalize != null) {
      if (normalize.customBasis != null) return null;
      if (stack == null) {
        if (normalize.basis != NormalizeType.sum) return null;
      } else if (normalize.basis != NormalizeType.max ||
          !setEquals(normalize.groupBy.toSet(), stack.groupBy.toSet()) ||
          transforms.indexOf(normalize) < transforms.indexOf(stack)) {
        return null;
      }
    }
    final groupBy = stack?.groupBy ?? normalize!.groupBy;
    String key(Datum item) => GroupUtil.groupKey(groupBy.map(item.rowDimData));
    final target = key(datum);
    final group = <({int index, int rowIndex, double value, double end})>[];
    final indices = <int>{};
    var total = 0.0;
    for (final item in view.context.dataManager.allMarkDatums(view.mark)) {
      if (key(item) != target) continue;
      final i = _indexOf(provider, item);
      final raw = read(item);
      final end = item.rowDimData(dim);
      if (i == null || !indices.add(i) || raw == null || raw < 0 || end is! num || !end.isFinite) return null;
      group.add((index: i, rowIndex: item.rowData.index, value: raw, end: end.toDouble()));
      total += raw;
    }
    if (group.length < 2 || !indices.contains(index) || total <= 0 || !total.isFinite) return null;

    var selected = index;
    if (pie) {
      // 饼图拖动的是扇区边界。保留之前的扇区，最后一片使用起边。
      group.sort((a, b) => a.end.compareTo(b.end));
      final position = group.indexWhere((row) => row.index == index);
      group.removeRange(0, math.min(position, group.length - 2));
      selected = group.first.index;
      selectedRow = group.first.rowIndex;
    }
    final base = group.firstWhere((row) => row.index == selected).value;
    final remaining = group.where((row) => row.index != selected).fold(0.0, (sum, row) => sum + row.value);
    if (remaining <= 0) return null;
    // 留出可再次拖动的份额。原本就很小的扇区或分段在起手时不跳变。
    final minimum = total * (pie ? 0.001 : 0.01);
    final lower = math.min(base, minimum);
    final upper = base + (remaining - math.min(remaining, minimum));
    for (final row in group) {
      _snapshot(row.index);
    }
    final factor = normalize == null ? 1.0 : total;
    return PointMoveEditPlan(base, factor, lower, upper, (next, change) {
      if (change == 0) return;
      final amount = base + change * factor;
      final ratio = (base + remaining - amount) / remaining;
      for (final row in group) {
        final value = row.index == selected ? amount : row.value * ratio;
        next[row.index] = write(next[row.index]!, row.rowIndex, value);
      }
    });
  }

  Object? _unwrapEncoded(Object? encoded) => encoded is Iterable ? encoded.lastOrNull : encoded;

  /// fieldName 也可能只是图例标题。只有新行重新编码得到目标值时才替换原始数据。
  D? _replaceValue(D row, FieldEncoder encoder, int rowIndex, double value) {
    if (row is! Map<String, dynamic> && row is! num) return null;
    Object? read(Object? item) => _unwrapEncoded(encoder.encode(item, rowIndex));

    bool matches(Object candidate, num expected) {
      if (!provider.acceptsRow(candidate)) return false;
      try {
        return read(candidate) == expected;
      } on TypeError {
        // 例如 Map 的 accessor 要求 int，不能向该字段写入 double。
        return false;
      }
    }

    final old = read(row);
    if (old == value) return row;
    if (row is num && row == old) {
      final next = provider is DataProvider<int> ? value.round() : value;
      if (matches(next, next)) return next as D;
    }
    if (row is! Map<String, dynamic>) return null;
    for (final key in {if (encoder.fieldName != null) encoder.fieldName!, encoder.dim.name, ...row.keys}) {
      if (row[key] != old) continue;
      final Map<String, dynamic> next;
      if (row is Map<String, int?> && provider is DataProvider<Map<String, int?>>) {
        next = row is Map<String, int>
            ? <String, int>{...row, key: value.round()}
            : <String, int?>{...row, key: value.round()};
      } else if (row is Map<String, double>) {
        next = <String, double>{...row, key: value};
      } else if (row is Map<String, num>) {
        next = <String, num>{...row, key: value};
      } else if (row is Map<String, Object>) {
        next = <String, Object>{...row, key: value};
      } else if (row is Map<String, double?>) {
        next = <String, double?>{...row, key: value};
      } else if (row is Map<String, num?>) {
        next = <String, num?>{...row, key: value};
      } else {
        next = <String, dynamic>{...row, key: value};
      }
      if (next[key] == old) return row;
      if (matches(next, next[key])) return next as D;
    }
    return null;
  }
}

typedef PointPreview = ({Offset point, Path path, String label});
