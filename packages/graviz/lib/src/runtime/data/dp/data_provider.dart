import 'dart:async';

import 'package:collection/collection.dart' show lowerBound;
import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

abstract class DataProvider<D> extends DataBucket<D> {
  static const int defaultIsolateThreshold = 512 * 1024;
  final Fun2<D, String>? idGetter;
  final List<DataTransform<D>> transform;
  final int isolateThreshold;
  final IsolateManager? isolateManager;
  Future<void>? _initFuture;
  bool _disposed = false;

  @protected
  bool get isDisposed => _disposed;

  // Record 等不可变行无法通过只读 accessor 构造新对象。将编辑值保存在编码阶段，
  // 让共享数据源的图层、增量刷新和重新执行的堆叠变换使用同一份数据。
  final _edits = <int, Map<Object, double>>{};

  DataProvider({
    this.idGetter,
    super.initialData,
    super.mergeDuration,
    super.syncEvent,
    this.transform = const [],
    this.isolateThreshold = defaultIsolateThreshold,
    this.isolateManager,
  });

  static DataProvider<D> of<D>(List<D> dataList, {Fun2<D, String>? idGetter}) {
    return ConstDataProvider<D>(dataList, idGetter: idGetter);
  }

  /// 读取指定行在 MarkTransform 之前的编码值，包含拖动产生的修改。
  // Mark 的行类型可能比数据源的 D 更宽，由 encoder.encode 校验实际输入行。
  Object? encodedValue(int index, Encoder encoder) {
    final value = encoder.encode(this[index], index);
    if (_edits.isEmpty || encoder is! FieldEncoder) return value;
    final edit = _edits[index]?[encoder.editKey];
    if (edit == null) return value;
    if (value is num) return edit;
    if (value is Iterable && value.isNotEmpty && value.last is num) {
      final range = List<Object?>.of(value);
      range.last = edit;
      return range;
    }
    return value;
  }

  @internal
  bool acceptsRow(Object? row) => row is D;

  @internal
  Map<Object, double> editsAt(int index) => _edits[index] ?? const {};

  @internal
  void setEditsAt(int index, Map<Object, double> edits) {
    if (mapEquals(editsAt(index), edits)) return;
    if (edits.isEmpty) {
      _edits.remove(index);
    } else {
      _edits[index] = Map.unmodifiable(edits);
    }
    notifyItemChanged(index);
  }

  @override
  void onDataChanged(DataEvent<D> event) {
    if (_edits.isEmpty) return;
    // 外部替换覆盖对应行，插入或删除只移动受影响的索引。
    switch (event) {
      case DataSetEvent() || DataClearEvent():
        _edits.clear();
      case DataReplaceEvent():
        if (event.oldItems.length == 1) {
          _edits.remove(event.start);
        } else {
          _edits.removeWhere((i, _) => i >= event.start && i < event.end);
        }
        _shiftEdits(event.end, event.newItems.length - event.oldItems.length);
      case DataAddEvent():
        _shiftEdits(event.index, event.items.length);
      case DataRemoveEvent():
        final previous = Map.of(_edits);
        _edits.clear();
        previous.forEach((index, values) {
          final count = lowerBound(event.indices, index);
          if (count == event.indices.length || event.indices[count] != index) {
            _edits[index - count] = values;
          }
        });
    }
  }

  void _shiftEdits(int start, int delta) {
    if (delta == 0 || start == length - delta) return;
    final shifted = {
      for (final entry in _edits.entries)
        if (entry.key >= start) entry.key + delta: entry.value,
    };
    _edits.removeWhere((i, _) => i >= start);
    _edits.addAll(shifted);
  }

  /// 分面等保留原始行的派生数据源也要带上对应的编码值。
  @protected
  void inheritEdits(DataProvider source) {
    if (source._edits.isEmpty) return;
    final byRow = {for (final e in source._edits.entries) source[e.key]: e.value};
    // 相等的重复行在派生数据源中没有唯一的来源。
    final seen = <Object?>{};
    for (final row in source.value) {
      if (byRow.containsKey(row) && !seen.add(row)) byRow.remove(row);
    }
    for (var i = 0; i < length; i++) {
      final edits = byRow[this[i]];
      if (edits != null) _edits[i] = edits;
    }
  }

  String buildId(Object? rawData) {
    final id = tryBuildId(rawData);
    if (id == null) {
      throw ArgumentError.value(rawData, 'rawData', 'Unable to build data id');
    }
    return id;
  }

  String? tryBuildId(Object? rawData) {
    final getter = idGetter;
    if (getter == null || rawData is! D) {
      return null;
    }
    return getter(rawData);
  }

  /// 并发调用共享一次初始化，只有失败后才允许重试。
  FutureOr<void> init() => _initFuture ??= Future<void>.microtask(() async {
    try {
      if (!_disposed) await onInit();
    } catch (_) {
      _initFuture = null;
      rethrow;
    }
  });

  @protected
  Future<void> onInit() async {
    final data = await buildTransformedData();
    if (!_disposed) mute(() => setData(data));
  }

  @protected
  Future<List<D>> buildTransformedData() async {
    final rows = onBuildDataTable();
    var data = rows is Future<List<D>> ? await rows : rows;
    for (final step in transform) {
      if (_disposed) break;
      final result = step.transform(data);
      data = result is Future<List<D>> ? await result : result;
    }
    return data;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @protected
  bool shouldUseIsolate(String source, {int? threshold}) {
    threshold ??= isolateThreshold;
    // Web 不支持 isolate，数据解析保留在当前事件循环
    if (kIsWeb || threshold < 0) {
      return false;
    }
    return source.length >= threshold;
  }

  @protected
  FutureOr<List<D>> onBuildDataTable();
}

typedef DataConverter<S, D> = FutureOr<List<D>> Function(S source);

abstract class AdapterDataProvider<S, D> extends DataProvider<D> {
  AdapterDataProvider({
    super.idGetter,
    super.initialData,
    super.mergeDuration,
    super.syncEvent,
    super.transform,
    super.isolateThreshold,
    super.isolateManager,
  });

  @nonVirtual
  @override
  FutureOr<List<D>> onBuildDataTable() async {
    final s = await onFetchSource();
    return onConvertData(s);
  }

  FutureOr<List<D>> onConvertData(S source);

  FutureOr<S> onFetchSource();
}
