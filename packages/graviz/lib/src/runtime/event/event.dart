import 'package:graviz/graviz.dart';

abstract class ProgramEvent extends ChartEvent {
  ProgramEvent({super.bubbles, super.cancelable, super.consumed, super.defaultPrevented, super.propagationStopped})
    : super(source: EventSource.program);
}

abstract class ChartEvent {
  final EventSource source;

  /// 是否允许冒泡
  final bool bubbles;

  /// 是否可以阻止默认行为
  final bool cancelable;

  bool _consumed;
  bool defaultPrevented;
  bool propagationStopped;

  /// 当前分发阶段
  EventPhase phase;

  /// 当前事件目标
  Object? target;

  /// 当前处理节点
  Object? currentTarget;

  ChartEvent({
    required this.source,
    this.bubbles = true,
    this.cancelable = true,
    bool consumed = false,
    this.defaultPrevented = false,
    this.propagationStopped = false,
    this.phase = EventPhase.target,
    this.target,
    this.currentTarget,
  }) : _consumed = consumed;

  bool get isConsumed => _consumed;

  void consume() {
    _consumed = true;
  }

  /// 停止后续传播
  void stopPropagation() {
    propagationStopped = true;
  }

  /// 阻止默认行为
  void preventDefault() {
    if (!cancelable) return;
    defaultPrevented = true;
  }

  /// 重置临时分发态（同一个事件对象重复派发时可选）
  void resetDispatchState({
    bool resetConsumed = false,
    bool resetDefaultPrevented = false,
    bool resetPropagationStopped = false,
    EventPhase phase = EventPhase.target,
    Object? target,
    Object? currentTarget,
  }) {
    if (resetConsumed) {
      _consumed = false;
    }
    if (resetDefaultPrevented) {
      defaultPrevented = false;
    }
    if (resetPropagationStopped) {
      propagationStopped = false;
    }
    this.phase = phase;
    this.target = target;
    this.currentTarget = currentTarget;
  }
}

final class EventSubscription implements Disposable {
  final EventDispatcher _dispatcher;
  final Type eventType;
  final int id;

  bool _disposed = false;

  EventSubscription._({required EventDispatcher dispatcher, required this.eventType, required this.id})
    : _dispatcher = dispatcher;

  bool get isDisposed => _disposed;

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _dispatcher._removeById(eventType, id);
  }
}

final class _EventListenerEntry {
  final int id;
  final void Function(ChartEvent event) callback;
  final int priority;
  final bool capture;

  bool removed = false;

  _EventListenerEntry({required this.id, required this.callback, required this.priority, required this.capture});
}

final class _ListenerBucket {
  final List<_EventListenerEntry> entries = [];
  bool dirty = false;
  int dispatchDepth = 0;

  void markDirty() {
    dirty = true;
  }

  void sortIfNeeded() {
    if (!dirty) return;
    entries.sort((a, b) {
      final r = b.priority.compareTo(a.priority);
      if (r != 0) return r;
      return a.id.compareTo(b.id);
    });
  }

  void compactIfNeeded() {
    if (dispatchDepth > 0 || !dirty) return;
    entries.removeWhere((e) => e.removed);
    dirty = false;
  }
}

final class EventDispatcher implements Disposable {
  final Map<Type, _ListenerBucket> _listenerMap = {};
  int _nextId = 1;
  bool _disposed = false;

  bool get isDisposed => _disposed;

  /// 注册监听
  ///
  /// [E] 为要监听的事件类型(必须为精确类型）
  /// [capture] 为 true 时，该监听器只在 capture 阶段触发
  /// [priority] 越大越先执行
  EventSubscription on<E extends ChartEvent>(
    void Function(E event) listener, {
    Priority priority = Priority.normal,
    bool capture = false,
  }) {
    final type = E;
    final bucket = _listenerMap.putIfAbsent(type, _ListenerBucket.new);
    final entry = _EventListenerEntry(
      id: _nextId++,
      priority: priority.value,
      capture: capture,
      callback: (event) => listener(event as E),
    );

    bucket.entries.add(entry);
    bucket.markDirty();
    bucket.sortIfNeeded();
    bucket.compactIfNeeded();

    return EventSubscription._(dispatcher: this, eventType: type, id: entry.id);
  }

  EventSubscription listener<E extends ChartEvent>(
    void Function(E event) call, {
    Priority priority = Priority.normal,
    bool capture = false,
  }) {
    return on<E>(call, priority: priority, capture: capture);
  }

  bool hasListener<E extends ChartEvent>() {
    final bucket = _listenerMap[E];
    if (bucket == null) return false;
    return bucket.entries.any((e) => !e.removed);
  }

  bool hasListenerOf(Type type) {
    final bucket = _listenerMap[type];
    if (bucket == null) return false;
    return bucket.entries.any((e) => !e.removed);
  }

  int removeAll<E extends ChartEvent>() {
    if (_disposed) return 0;

    final bucket = _listenerMap[E];
    if (bucket == null) return 0;

    int count = 0;
    for (final entry in bucket.entries) {
      if (!entry.removed) {
        entry.removed = true;
        count++;
      }
    }

    bucket.markDirty();
    bucket.compactIfNeeded();

    if (bucket.entries.isEmpty) {
      _listenerMap.remove(E);
    }

    return count;
  }

  void clear() {
    for (final bucket in _listenerMap.values) {
      for (final entry in bucket.entries) {
        entry.removed = true;
      }
      bucket.entries.clear();
      bucket.dirty = false;
      bucket.dispatchDepth = 0;
    }
    _listenerMap.clear();
  }

  void dispatch(ChartEvent event) {
    _dispatchByType(event.runtimeType, event);
  }

  void _dispatchByType(Type type, ChartEvent event, {bool? capture}) {
    final bucket = _listenerMap[type];
    if (bucket == null) return;
    bucket.dispatchDepth++;
    try {
      bucket.sortIfNeeded();
      final snapshot = List<_EventListenerEntry>.from(bucket.entries);
      for (final entry in snapshot) {
        if (entry.removed) continue;
        if (capture != null && entry.capture != capture) continue;
        if (event.propagationStopped) break;
        entry.callback(event);
      }
    } finally {
      bucket.dispatchDepth--;
      bucket.compactIfNeeded();
      if (bucket.entries.isEmpty) {
        _listenerMap.remove(type);
      }
    }
  }

  bool _removeById(Type eventType, int id) {
    final bucket = _listenerMap[eventType];
    if (bucket == null) return false;

    for (final entry in bucket.entries) {
      if (entry.id == id && !entry.removed) {
        entry.removed = true;
        bucket.markDirty();
        bucket.compactIfNeeded();

        if (bucket.entries.isEmpty) {
          _listenerMap.remove(eventType);
        }
        return true;
      }
    }
    return false;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    clear();
  }
}
