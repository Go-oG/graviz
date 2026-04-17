import 'dart:collection';

import 'package:graviz/graviz.dart';

abstract interface class ChartAction {
  const ChartAction();
}

abstract mixin class ActionHandler implements Disposable {
  int get priority => Priority.normal.value;

  bool canHandleAction(Context c, covariant ChartAction action) => true;

  HandleResult handleAction(Context c, covariant ChartAction action);

  List<Type> get supportActionType;

  @override
  void dispose() {}
}

final class ActionDispatcher implements Disposable {
  final Map<Type, _HandlerBucket> _bucketMap = <Type, _HandlerBucket>{};

  final Map<ActionHandler, List<Type>> _handlerTypes = HashMap<ActionHandler, List<Type>>.identity();

  bool _disposed = false;

  bool get isDisposed => _disposed;

  bool get isEmpty => _handlerTypes.isEmpty;

  ActionSubscription addHandler(ActionHandler handler) {
    _checkNotDisposed();

    // 避免同一个 handler 被重复注册
    if (_handlerTypes.containsKey(handler)) {
      return ActionSubscription._(dispatcher: this, handler: handler);
    }

    final types = _normalizeTypes(handler.supportActionType);
    if (types.isEmpty) {
      return ActionSubscription._(dispatcher: this, handler: handler);
    }

    _handlerTypes[handler] = types;

    for (final type in types) {
      final bucket = _bucketMap.putIfAbsent(type, _HandlerBucket.new);
      bucket.add(handler);
    }

    return ActionSubscription._(dispatcher: this, handler: handler);
  }

  void clear() {
    if (_handlerTypes.isEmpty) {
      _bucketMap.clear();
      return;
    }

    final handlers = List<ActionHandler>.from(_handlerTypes.keys);

    _bucketMap.clear();
    _handlerTypes.clear();

    for (final handler in handlers) {
      handler.dispose();
    }
  }

  HandleResult dispatch(Context c, ChartAction action) {
    return _dispatchByType(c, action.runtimeType, action);
  }

  HandleResult _dispatchByType(Context c, Type type, ChartAction action) {
    final bucket = _bucketMap[type];
    if (bucket == null || bucket.isEmpty) {
      return HandleResult.continuance;
    }

    return bucket.dispatch(c, action);
  }

  void _remove(ActionHandler handler, {bool disposeHandler = true}) {
    final types = _handlerTypes.remove(handler);
    if (types == null || types.isEmpty) {
      return;
    }

    for (final type in types) {
      final bucket = _bucketMap[type];
      if (bucket == null) {
        continue;
      }

      bucket.remove(handler);

      if (bucket.isEmpty) {
        _bucketMap.remove(type);
      }
    }

    if (disposeHandler) {
      handler.dispose();
    }
  }

  List<Type> _normalizeTypes(List<Type> types) {
    if (types.isEmpty) {
      return const <Type>[];
    }

    // 去重并保持原顺序
    final result = <Type>[];
    final seen = <Type>{};
    for (final type in types) {
      if (seen.add(type)) {
        result.add(type);
      }
    }
    return List<Type>.unmodifiable(result);
  }

  void _checkNotDisposed() {
    if (_disposed) {
      throw StateError('ActionDispatcher has been disposed');
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    clear();
    _disposed = true;
  }
}

final class ActionSubscription implements Disposable {
  final ActionDispatcher _dispatcher;
  final ActionHandler _handler;
  bool _isDisposed = false;

  ActionSubscription._({required ActionDispatcher dispatcher, required ActionHandler handler})
    : _handler = handler,
      _dispatcher = dispatcher;

  bool get isDisposed => _isDisposed;

  int get priority => _handler.priority;

  @override
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _dispatcher._remove(_handler, disposeHandler: true);
  }
}

/// 单个 action type 对应一个 bucket
final class _HandlerBucket {
  List<ActionHandler> _handlers = <ActionHandler>[];

  /// > 0 表示当前正在 dispatch
  int _dispatchDepth = 0;

  bool get isEmpty => _handlers.isEmpty;

  void add(ActionHandler handler) {
    final list = _writableHandlers();
    final index = _findInsertIndex(list, handler.priority);
    list.insert(index, handler);
  }

  void remove(ActionHandler handler) {
    if (_handlers.isEmpty) return;

    final list = _writableHandlers();
    for (int i = 0; i < list.length; i++) {
      if (identical(list[i], handler)) {
        list.removeAt(i);
        return;
      }
    }
  }

  HandleResult dispatch(Context c, ChartAction action) {
    if (_handlers.isEmpty) {
      return HandleResult.continuance;
    }

    _dispatchDepth++;
    final current = _handlers;
    try {
      for (int i = 0; i < current.length; i++) {
        final handler = current[i];
        if (!handler.canHandleAction(c, action)) {
          continue;
        }
        final result = handler.handleAction(c, action);
        if (result == HandleResult.stopped) {
          return HandleResult.stopped;
        }
      }
      return HandleResult.continuance;
    } finally {
      _dispatchDepth--;
    }
  }

  List<ActionHandler> _writableHandlers() {
    if (_dispatchDepth == 0) {
      return _handlers;
    }

    // copy-on-write：
    // 当前正在 dispatch，不能直接改当前正在遍历的数组
    final copied = List<ActionHandler>.from(_handlers);
    _handlers = copied;
    return copied;
  }

  /// priority 越大越先执行
  int _findInsertIndex(List<ActionHandler> list, int priority) {
    int low = 0;
    int high = list.length;
    while (low < high) {
      final mid = low + ((high - low) >> 1);
      final midPriority = list[mid].priority;
      if (priority > midPriority) {
        high = mid;
      } else {
        low = mid + 1;
      }
    }
    return low;
  }
}

class ProxyActionHandler extends ActionHandler {
  final List<Type> actionTypes;
  final Fun3<Context, ChartAction, HandleResult> call;

  ProxyActionHandler({required this.call, required this.actionTypes});

  @override
  HandleResult handleAction(Context c, covariant ChartAction action) {
    return call(c, action);
  }

  @override
  List<Type> get supportActionType => actionTypes;
}
