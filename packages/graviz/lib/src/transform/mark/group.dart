import 'package:graviz/graviz.dart';

final class ReducerItem {
  ///写入结果对应的Dim
  final Dim resultDim;

  ///值来源的Dim
  final Dim valueDim;

  final Reducer reducer;

  ReducerItem({
    required this.resultDim,
    required this.valueDim,
    required this.reducer,
  });

  ReducerItem.of({required Dim dim, required this.reducer})
    : resultDim = dim,
      valueDim = dim;
}

class GroupNTransform extends MarkTransform {
  final List<Dim> groupBy;
  final List<ReducerItem> reducers;

  const GroupNTransform({required this.groupBy, this.reducers = const []});

  @override
  List<DataRow> onPreBuild(context, mark, List<DataRow> input) {
    if (input.isEmpty || groupBy.isEmpty) return input;
    final groups = TransformUtil.groupRows(input, groupBy);
    final result = <DataRow>[];
    var index = 0;

    for (final group in groups.values) {
      if (group.isEmpty) continue;
      final seed = group.first;
      final out = DataRow(
        rawData: TransformUtil.mergeRawData(group),
        index: index++,
      );
      TransformUtil.copyAllDims(seed, out);
      final indexes = group.map((row) => row.index).toList(growable: false);
      for (final item in reducers) {
        final values = group.map((row) => row[item.valueDim]).toList();
        out[item.resultDim] = item.reducer(indexes, values);
      }

      result.add(out);
    }
    return result;
  }

  @override
  List<Object?> get props => [groupBy, reducers];

  @override
  Set<Dim> get dataDimSets =>
      Set.unmodifiable([...groupBy, ...reducers.map((item) => item.valueDim)]);
}

class GroupTransform extends GroupNTransform {
  const GroupTransform({
    super.groupBy = const [Dim.x, Dim.y],
    super.reducers = const [],
  });
}

class GroupXTransform extends GroupNTransform {
  const GroupXTransform({super.reducers = const []})
    : super(groupBy: const [Dim.x]);
}

class GroupYTransform extends GroupNTransform {
  const GroupYTransform({super.reducers = const []})
    : super(groupBy: const [Dim.y]);
}

class GroupColorTransform extends GroupNTransform {
  const GroupColorTransform({super.reducers = const []})
    : super(groupBy: const [Dim.style]);
}
