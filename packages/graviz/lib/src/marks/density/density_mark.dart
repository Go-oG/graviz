import 'dart:async';

import 'package:graviz/graviz.dart';

class DensityMark extends Mark<Map<String, Object?>> {
  final KdeTransform kdeTransform;
  final DataProvider<Map<String, Object?>> _sourceDataProvider;

  DensityMark({
    required super.encoders,
    required DataProvider<Map<String, Object?>> dataProvider,
    required this.kdeTransform,
    super.animation,
    super.backgroundColor,
    super.clip,
    super.coordId,
    super.expectedStyleType = StyleType.fill,
    super.id,
    super.label,
    super.lineStyle,
    super.tileCache,
    super.shapeBuilder,
    super.stateResolver,
    super.tooltip,
    super.transforms,
    super.expectedCoordType = CoordType.grid,
    super.defaultShape = DensityLayoutAttr.defaultShape,
    MarkLayout? layoutTransform,
  }) : _sourceDataProvider = dataProvider,
       super(
         dataProvider: _DensityDataProvider(source: dataProvider, kdeTransform: kdeTransform),
         layoutTransform: layoutTransform ?? const DensityLayout(),
       );

  @override
  MarkView asView(Context context) => DensityView(context, this);

  @override
  Mark<Map<String, Object?>> copyWith({
    required String id,
    required String coordId,
    required List<Encoder<Map<String, Object?>>> encoders,
    required DataProvider<Map<String, Object?>> dataProvider,
  }) {
    return DensityMark(
      id: id,
      coordId: coordId,
      encoders: encoders,
      dataProvider: dataProvider,
      kdeTransform: kdeTransform,
      animation: animation,
      backgroundColor: backgroundColor,
      clip: clip,
      expectedStyleType: expectedStyleType,
      label: label,
      lineStyle: lineStyle,
      tileCache: tileCache,
      shapeBuilder: shapeBuilder,
      stateResolver: stateResolver,
      tooltip: tooltip,
      expectedCoordType: expectedCoordType,
      defaultShape: defaultShape,
      transforms: rawInputTransforms,
      layoutTransform: layoutTransform,
    );
  }

  @override
  DataProvider<Map<String, Object?>> copyDataProvider(
    bool Function(Object? data, int index)? filter, {
    List<int> Function(List<Object?> source)? indexSelector,
  }) {
    if (indexSelector != null) {
      return TransformDataProvider<Map<String, Object?>, Map<String, Object?>>(
        source: _sourceDataProvider,
        converter: (source) {
          final indices = indexSelector(source);
          return [for (final i in indices) source[i]];
        },
        idGetter: _sourceDataProvider.idGetter,
      );
    }
    if (filter == null) {
      return _sourceDataProvider;
    }
    return TransformDataProvider<Map<String, Object?>, Map<String, Object?>>(
      source: _sourceDataProvider,
      converter: (source) {
        final result = <Map<String, Object?>>[];
        for (var i = 0; i < source.length; i++) {
          final item = source[i];
          if (filter(item, i)) {
            result.add(item);
          }
        }
        return result;
      },
      idGetter: _sourceDataProvider.idGetter,
    );
  }

  @override
  MarkType get markType => MarkType.density;

  @override
  List<MarkTransform> preInferenceTransform() {
    return [_DensityFieldTransform(this), const MaybeZeroXTransform()];
  }

  @override
  List<MarkTransform> postInferenceTransform() => const [MaybeSeriesTransform()];
}

final class _DensityFieldTransform extends MarkTransform {
  final DensityMark mark;

  const _DensityFieldTransform(this.mark);

  @override
  Set<Dim> get dataDimSets => {Dim.of(mark.kdeTransform.densityField)};
}

final class _DensityDataProvider extends TransformDataProvider<Map<String, Object?>, Map<String, Object?>> {
  _DensityDataProvider({required super.source, required this.kdeTransform})
    : super(converter: (source) => _buildDensityRows(source, kdeTransform));

  final KdeTransform kdeTransform;
}

FutureOr<List<Map<String, Object?>>> _buildDensityRows(
  List<Map<String, Object?>> source,
  KdeTransform kdeTransform,
) async {
  if (source.isEmpty) {
    return const [];
  }

  final retainedFields = _retainedFields(source, kdeTransform);
  final grouped = kdeTransform.groupBy.isEmpty ? {'': source} : DTransformUtil.groupRows(source, kdeTransform.groupBy);
  final result = <Map<String, Object?>>[];
  for (final rows in grouped.values) {
    if (rows.isEmpty) {
      continue;
    }
    final kdeRows = await kdeTransform.transformGroup(rows);
    result.addAll(_packKdeRows(kdeRows, retainedFields, rows.first, kdeTransform));
  }
  return result;
}

Set<String> _retainedFields(List<Map<String, Object?>> source, KdeTransform kdeTransform) {
  final kdeFields = kdeTransform.asFields.toSet();
  final fields = <String>{...kdeTransform.groupBy};
  for (final row in source) {
    for (final key in row.keys) {
      if (!kdeTransform.fields.contains(key) && !kdeFields.contains(key)) {
        fields.add(key);
      }
    }
  }
  return fields;
}

Iterable<Map<String, Object?>> _packKdeRows(
  List<Map<String, Object?>> kdeRows,
  Set<String> retainedFields,
  Map<String, Object?> sourceSeed,
  KdeTransform kdeTransform,
) {
  if (kdeRows.isEmpty) {
    return const [];
  }

  final xField = kdeTransform.xField;
  final yField = kdeTransform.yField;
  final retained = DTransformUtil.pickFields(sourceSeed, retainedFields);
  if (kdeTransform.asFields.length <= 2) {
    return [
      {
        ...retained,
        xField: [for (final row in kdeRows) row[xField]],
        yField: _normalizeDensity(kdeRows.map((row) => row[yField])),
      },
    ];
  }

  final grouped = DTransformUtil.groupRows(kdeRows, [xField]);
  final densityField = kdeTransform.densityField;
  return [
    for (final entry in grouped.entries)
      {
        ...retained,
        xField: entry.value.first[xField],
        yField: [for (final row in entry.value) row[yField]],
        densityField: _normalizeDensity(entry.value.map((row) => row[densityField])),
      },
  ];
}

List<double> _normalizeDensity(Iterable<Object?> values) {
  final numbers = DTransformUtil.numbersOf(values);
  if (numbers.isEmpty) {
    return const [];
  }

  final maxValue = numbers.fold<double>(0, (max, value) => value > max ? value : max);
  if (maxValue <= 0 || !maxValue.isFinite) {
    return List<double>.filled(numbers.length, 0);
  }
  return [for (final value in numbers) value / maxValue * 0.42];
}
