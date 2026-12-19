import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

/// 支持变更事件和聚合提交的数据容器
///
/// 每次数据修改都会发布独立的 [DataEvent]
/// 同一合并周期内的事件会汇总为一个 [DataCommit]
class DataBucket<T> with VersionMixin implements Disposable {
  DataBucket({Iterable<T>? initialData, this.mergeDuration = Duration.zero, this.syncEvent = false}) {
    if (initialData != null) {
      _data.addAll(initialData);
    }

    _eventController = StreamController<DataEvent<T>>.broadcast(sync: syncEvent);
    _commitController = StreamController<DataCommit<T>>.broadcast(sync: syncEvent);
  }

  /// 多次变更合并为一次提交的时间窗口
  /// 为 [Duration.zero] 时会在下一个微任务中提交
  final Duration mergeDuration;

  /// 是否同步发送变更事件和提交
  final bool syncEvent;

  final List<T> _data = <T>[];
  List<T>? _rowSnapshot;
  int _dataRevision = 0;
  int _lastCommitVersion = 0;

  /// 实际发布到 commits 的版本。单独调用 updateVersion 不会生成提交。
  @internal
  int get lastCommitVersion => _lastCommitVersion;

  /// 与提交版本独立，数据每次变更时更新，包括同批次和静默变更。
  @internal
  int get dataRevision => _dataRevision;

  late final StreamController<DataEvent<T>> _eventController;
  late final StreamController<DataCommit<T>> _commitController;

  final List<DataEvent<T>> _pendingEvents = <DataEvent<T>>[];
  final List<String?> _batchStack = <String?>[];

  bool _mute = false;
  bool _disposed = false;
  bool _flushScheduled = false;
  Timer? _flushTimer;

  /// 每次数据变更产生的事件流
  Stream<DataEvent<T>> get events => _eventController.stream;

  /// 按合并周期汇总后的提交流
  Stream<DataCommit<T>> get commits => _commitController.stream;

  /// 当前数据的只读视图
  UnmodifiableListView<T> get value => UnmodifiableListView(_data);

  /// 提交和各 Mark 共用同一份只读浅快照。替换、增删或静默写入后按需重建。
  @internal
  List<T> get rowSnapshot => _rowSnapshot ??= List<T>.unmodifiable(_data);

  int get length => _data.length;
  bool get isEmpty => _data.isEmpty;
  bool get isNotEmpty => _data.isNotEmpty;

  /// 返回指定索引处的数据
  T operator [](int index) => _data[index];

  String? get _currentLabel => _batchStack.isEmpty ? null : _batchStack.last;

  void add(T item, {String? label}) {
    _assertNotDisposed();
    final index = _data.length;
    _data.add(item);
    _sendEvent(DataAddEvent<T>(index: index, items: [item], label: label ?? _currentLabel));
  }

  void addAll(Iterable<T> items, {String? label}) {
    _assertNotDisposed();
    if (items.isEmpty) return;
    final index = _data.length;
    _data.addAll(items);
    _sendEvent(DataAddEvent<T>(index: index, items: items, label: label ?? _currentLabel));
  }

  void insert(int index, T item, {String? label}) {
    _assertNotDisposed();
    _data.insert(index, item);
    _sendEvent(DataAddEvent<T>(index: index, items: [item], label: label ?? _currentLabel));
  }

  void insertAll(int index, Iterable<T> items, {String? label}) {
    _assertNotDisposed();
    final list = items.toList();
    if (list.isEmpty) return;
    _data.insertAll(index, list);
    _sendEvent(DataAddEvent<T>(index: index, items: list, label: label ?? _currentLabel));
  }

  /// 移除第一个与 [item] 相等的数据项
  /// 移除成功时返回 `true`
  bool remove(T item, {String? label}) {
    _assertNotDisposed();
    final index = _data.indexOf(item);
    if (index < 0) return false;

    final removed = _data.removeAt(index);
    _sendEvent(DataRemoveEvent<T>(indices: [index], items: [removed], label: label ?? _currentLabel));
    return true;
  }

  /// 移除并返回指定索引处的数据项
  T removeAt(int index, {String? label}) {
    _assertNotDisposed();
    final removed = _data.removeAt(index);
    _sendEvent(DataRemoveEvent<T>(indices: [index], items: [removed], label: label ?? _currentLabel));
    return removed;
  }

  /// 移除所有满足 [test] 的数据项并返回移除数量
  int removeWhere(bool Function(T item) test, {String? label}) {
    _assertNotDisposed();
    if (_data.isEmpty) return 0;
    final removedItems = <T>[];
    final removedIndices = <int>[];

    for (int i = _data.length - 1; i >= 0; i--) {
      final item = _data[i];
      if (!test(item)) continue;
      removedItems.add(item);
      removedIndices.add(i);
      _data.removeAt(i);
    }

    if (removedItems.isEmpty) return 0;
    final items = removedItems.reversed.toList();
    final indices = removedIndices.reversed.toList();
    _sendEvent(DataRemoveEvent<T>(indices: indices, items: items, label: label ?? _currentLabel));
    return items.length;
  }

  /// 清空全部数据
  void clear({String? label}) {
    _assertNotDisposed();
    if (_data.isEmpty) return;
    final old = List<T>.from(_data);
    _data.clear();
    _sendEvent(DataClearEvent<T>(oldData: old, label: label ?? _currentLabel));
  }

  /// 使用 [newData] 替换全部数据
  void setData(Iterable<T> newData, {String? label}) {
    _assertNotDisposed();
    final oldData = List<T>.from(_data);
    final next = newData.toList();

    _data
      ..clear()
      ..addAll(next);
    _sendEvent(DataSetEvent<T>(oldData: oldData, newData: next, label: label ?? _currentLabel));
  }

  /// 替换指定索引处的数据项
  void setAt(int index, T value, {String? label}) {
    replaceRange(index, index + 1, [value], label: label);
  }

  /// 使用 [replacements] 替换从 [start] 到 [end] 的左闭右开区间
  void replaceRange(int start, int end, Iterable<T> replacements, {String? label}) {
    _assertNotDisposed();
    final newItems = replacements.toList();
    final oldItems = _data.sublist(start, end);
    _data.replaceRange(start, end, newItems);
    _sendEvent(
      DataReplaceEvent<T>(
        start: start,
        end: end,
        oldItems: oldItems,
        newItems: newItems,
        label: label ?? _currentLabel,
      ),
    );
  }

  /// 在 [action] 完成后将其中的变更合并为一次提交
  ///
  /// 每次数据修改仍会产生独立的变更事件
  R batch<R>(R Function() action, {String? label}) {
    _assertNotDisposed();
    _batchStack.add(label);
    try {
      return action();
    } finally {
      _batchStack.removeLast();
      if (_batchStack.isEmpty) {
        _flushNow(force: true);
      }
    }
  }

  /// 在异步 [action] 完成后将其中的变更合并为一次提交
  ///
  /// 每次数据修改仍会产生独立的变更事件
  FutureOr<R> batchAsync<R>(FutureOr<R> Function() action, {String? label}) async {
    _assertNotDisposed();
    _batchStack.add(label);

    try {
      return await action();
    } finally {
      _batchStack.removeLast();
      if (_batchStack.isEmpty) {
        _flushNow(force: true);
      }
    }
  }

  /// 执行 [action] 并抑制期间产生的变更事件和提交
  ///
  /// 数据修改本身仍然生效
  R mute<R>(R Function() action) {
    _assertNotDisposed();
    final old = _mute;
    _mute = true;

    try {
      return action();
    } finally {
      _mute = old;
    }
  }

  /// 子类在通知监听器前同步与原始行关联的状态，包括静默修改。
  @protected
  void onDataChanged(DataEvent<T> event) {}

  /// 行对象未替换，但该行的内容需要重新计算。
  @protected
  void notifyItemChanged(int index) {
    _assertNotDisposed();
    final items = [this[index]];
    _sendEvent(DataReplaceEvent<T>(start: index, end: index + 1, oldItems: items, newItems: items), dataChanged: false);
  }

  void _sendEvent(DataEvent<T> event, {bool dataChanged = true}) {
    _dataRevision++;
    if (dataChanged) {
      _rowSnapshot = null;
      onDataChanged(event);
    }
    if (_disposed || _mute || _eventController.isClosed) return;
    _eventController.add(event);
    _pendingEvents.add(event);
    if (_batchStack.isNotEmpty) return;
    _scheduleFlush();
  }

  void _scheduleFlush() {
    if (_disposed || _flushScheduled) return;
    _flushScheduled = true;
    if (mergeDuration == Duration.zero) {
      scheduleMicrotask(() => _flushNow());
    } else {
      _flushTimer?.cancel();
      _flushTimer = Timer(mergeDuration, _flushNow);
    }
  }

  void _flushNow({bool force = false}) {
    if (_disposed || _commitController.isClosed) return;
    if (_pendingEvents.isEmpty && !force) return;

    _flushTimer?.cancel();
    _flushTimer = null;
    _flushScheduled = false;

    if (_pendingEvents.isEmpty) return;

    updateVersion();

    final commit = _buildCommit(version: version, events: _pendingEvents);
    _pendingEvents.clear();
    if (!commit.isEmpty) {
      _lastCommitVersion = commit.version;
      _commitController.add(commit);
    }
  }

  DataCommit<T> _buildCommit({required int version, required List<DataEvent<T>> events}) {
    final addedItems = <T>[];
    final removedItems = <T>[];
    final dirtyRanges = <IntRange>[];

    bool fullRebuild = false;
    String? label;

    for (final e in events) {
      label ??= e.label;
      switch (e) {
        case DataAddEvent():
          addedItems.addAll(e.items);
          dirtyRanges.add(IntRange(e.index, e.index + e.items.length));
          break;
        case DataRemoveEvent():
          removedItems.addAll(e.items);
          fullRebuild = true;
          break;
        case DataReplaceEvent():
          if (e.oldItems.length != e.newItems.length) {
            fullRebuild = true;
          } else {
            dirtyRanges.add(IntRange(e.start, e.start + e.newItems.length));
          }
          break;
        case DataSetEvent():
        case DataClearEvent():
          fullRebuild = true;
          break;
      }
    }

    final mergedRanges = fullRebuild ? const <IntRange>[] : Range.mergeRanges(dirtyRanges);

    return DataCommit<T>(
      bucket: this,
      version: version,
      label: label,
      events: List.unmodifiable(events),
      dirtyRanges: mergedRanges,
      addedItems: addedItems,
      removedItems: removedItems,
      fullRebuild: fullRebuild,
      snapshot: rowSnapshot,
    );
  }

  void _assertNotDisposed() {
    if (_disposed) {
      throw StateError('DataBucket has been disposed.');
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _rowSnapshot = null;

    _flushTimer?.cancel();
    _flushTimer = null;

    unawaited(_eventController.close());
    unawaited(_commitController.close());
  }
}

/// 数据变更事件的基类
sealed class DataEvent<T> {
  /// 事件创建时间
  final DateTime timestamp;

  /// 用于标识变更来源或用途的标签
  final String? label;

  DataEvent({this.label}) : timestamp = DateTime.now();
}

/// 新增数据事件
class DataAddEvent<T> extends DataEvent<T> {
  /// 新增数据在变更后列表中的起始索引
  final int index;

  /// 新增的数据项
  final Iterable<T> items;

  DataAddEvent({required this.index, required this.items, super.label});

  @override
  String toString() => 'DataAddEvent(index: $index, items: $items, label: $label)';
}

/// 移除数据事件
class DataRemoveEvent<T> extends DataEvent<T> {
  /// 被移除数据在变更前列表中的索引
  final List<int> indices;

  /// 被移除的数据项
  final List<T> items;

  DataRemoveEvent({required this.indices, required this.items, super.label});

  @override
  String toString() => 'DataRemoveEvent(indices: $indices, items: $items, label: $label)';
}

/// 全量替换数据事件
class DataSetEvent<T> extends DataEvent<T> {
  /// 替换前的数据
  final List<T> oldData;

  /// 替换后的数据
  final List<T> newData;

  DataSetEvent({required this.oldData, required this.newData, super.label});

  @override
  String toString() => 'DataSetEvent(oldLength: ${oldData.length}, newLength: ${newData.length}, label: $label)';
}

/// 清空数据事件
class DataClearEvent<T> extends DataEvent<T> {
  /// 清空前的数据
  final List<T> oldData;

  DataClearEvent({required this.oldData, super.label});

  @override
  String toString() => 'DataClearEvent(oldLength: ${oldData.length}, label: $label)';
}

/// 区间替换数据事件
class DataReplaceEvent<T> extends DataEvent<T> {
  /// 替换区间的起始索引
  final int start;

  /// 替换区间的右侧排他索引
  final int end;

  /// 被替换的数据项
  final List<T> oldItems;

  /// 替换后的数据项
  final List<T> newItems;

  DataReplaceEvent({
    required this.start,
    required this.end,
    required this.oldItems,
    required this.newItems,
    super.label,
  });

  @override
  String toString() {
    return 'DataReplaceEvent(start: $start, end: $end, oldLength: ${oldItems.length}, '
        'newLength: ${newItems.length}, label: $label)';
  }
}

/// 一个合并周期内的数据变更汇总
class DataCommit<T> {
  /// 产生本次提交的数据容器
  final DataBucket<T> bucket;

  /// 本次提交对应的数据版本
  final int version;

  /// 本次提交中首个非空事件标签
  final String? label;

  /// 本次提交包含的变更事件
  final List<DataEvent<T>> events;

  /// 可进行局部更新的左闭右开索引区间
  ///
  /// [fullRebuild] 为 `true` 时该列表为空
  final List<IntRange> dirtyRanges;

  /// 由新增事件加入的数据项
  final List<T> addedItems;

  /// 由移除事件删除的数据项
  final List<T> removedItems;

  /// 是否需要基于完整快照重新构建
  final bool fullRebuild;

  /// 提交时全部数据的只读快照
  final List<T> snapshot;

  const DataCommit({
    required this.bucket,
    required this.version,
    required this.label,
    required this.events,
    required this.dirtyRanges,
    required this.addedItems,
    required this.removedItems,
    required this.fullRebuild,
    required this.snapshot,
  });

  /// 本次提交是否不包含任何变更事件
  bool get isEmpty => events.isEmpty;

  /// 本次提交是否包含影响数据结构的变更
  bool get hasStructuralChange => fullRebuild || addedItems.isNotEmpty || removedItems.isNotEmpty;
}
