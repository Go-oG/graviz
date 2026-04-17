import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart';

abstract class DataProvider<D> extends DataBucket<D> {
  static const int defaultIsolateThreshold = 512 * 1024;
  final Fun2<D, String>? idGetter;
  final List<DataTransform<D>> transform;
  final int isolateThreshold;
  final IsolateManager? isolateManager;
  bool _initialized = false;
  FutureOr<void>? _initFuture;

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

  FutureOr<void> init() {
    if (_initialized) {
      return Future.value();
    }

    final future = _initFuture;
    if (future != null) {
      return future;
    }

    final next = Future<void>.microtask(_doInit);
    _initFuture = next;
    unawaited(next.then<void>(
        (_) {
          if (identical(_initFuture, next)) {
            _initFuture = null;
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          if (identical(_initFuture, next)) {
            _initFuture = null;
          }
        },
      ),
    );
    return next;
  }

  FutureOr<void> _doInit() async {
    var data = await onBuildDataTable();
    for (var tr in transform) {
      data = await tr.transform(data);
    }

    ///第一次不发送事件
    mute(() => setData(data));

    _initialized = true;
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
