import 'dart:async';

import 'package:graviz/graviz.dart';

typedef DataProviderConverter<S, D> = FutureOr<List<D>> Function(List<S> source);

class TransformDataProvider<S, D> extends DataProvider<D> {
  final DataProvider<S> source;
  final DataProviderConverter<S, D> converter;

  StreamSubscription<DataCommit<S>>? _sourceSub;
  int _refreshToken = 0;
  bool _disposed = false;

  TransformDataProvider({
    required this.source,
    required this.converter,
    super.idGetter,
    super.mergeDuration,
    super.syncEvent,
    super.initialData,
    super.transform,
  });

  @override
  FutureOr<List<D>> onBuildDataTable() async {
    await source.init();
    if (_disposed) {
      return value;
    }
    final data = await converter(source.value);
    if (_disposed) {
      return value;
    }
    _ensureSourceSub();
    return data;
  }

  void _ensureSourceSub() {
    _sourceSub ??= source.commits.listen((event) {
      unawaited(
        Future.sync(() => _refresh(event.label)).catchError((Object e, StackTrace s) {
          logE('TransformDataProvider._refresh failed: $e', s);
        }),
      );
    });
  }

  FutureOr<void> _refresh(String? label) async {
    final token = ++_refreshToken;
    try {
      final data = await converter(source.value);
      if (_disposed || token != _refreshToken) {
        return;
      }
      setData(data, label: label);
    } catch (e, s) {
      logE(e, s);
    }
  }

  @override
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    unawaited(
      _sourceSub?.cancel().catchError((Object e, StackTrace s) {
        logE('StreamSubscription.cancel failed: $e', s);
      }),
    );

    _sourceSub = null;
    super.dispose();
  }
}
