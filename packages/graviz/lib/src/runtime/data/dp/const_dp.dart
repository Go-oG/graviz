import 'dart:async';

import 'package:graviz/graviz.dart';

class ConstDataProvider<D> extends DataProvider<D> {
  final List<D> dataList;

  ConstDataProvider(this.dataList, {super.idGetter, super.mergeDuration, super.syncEvent, super.transform});

  @override
  FutureOr<List<D>> onBuildDataTable() => dataList;
}

ConstDataProvider<D> constData<D>(List<D> data, {Fun2<D, String>? idGetter, List<DataTransform<D>>? transform}) =>
    ConstDataProvider(data, idGetter: idGetter, transform: transform ?? const []);

extension IterableDataProviderExt<T> on Iterable<T> {
  ConstDataProvider<T> asDataProvider({
    Fun2<T, String>? idGetter,
    List<DataTransform<T>> transform = const [],
  }) => ConstDataProvider<T>(toList(growable: false), idGetter: idGetter, transform: transform);
}
