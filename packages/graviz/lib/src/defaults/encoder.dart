import 'package:graviz/graviz.dart';

///=================编码相关的=====================
Encoder<T> xField<T extends Map>(
  String field, {
  String? fieldName,
  ScaleSpec? scale,
  bool independent = false,
  String? scaleId,
}) {
  return fieldEncoder<T>(
    dim: Dim.x,
    field: field,
    fieldName: fieldName ?? field,
    scale: scale,
    independent: independent,
    scaleId: scaleId,
  );
}

Encoder<T> xFields<T extends Map>(
  Iterable<String> field, {
  String? fieldName,
  ScaleSpec? scale,
  bool independent = false,
  String? scaleId,
}) {
  return fieldsEncoder<T>(
    dim: Dim.x,
    field: field,
    fieldName: fieldName,
    scale: scale,
    independent: independent,
    scaleId: scaleId,
  );
}

Encoder<T> yField<T extends Map>(
  String field, {
  String? fieldName,
  ScaleSpec? scale,
  bool independent = false,
  String? scaleId,
}) {
  return fieldEncoder<T>(
    dim: Dim.y,
    field: field,
    scaleId: scaleId,
    fieldName: fieldName ?? field,
    scale: scale,
    independent: independent,
  );
}

Encoder<T> yFields<T extends Map>(
  Iterable<String> field, {
  String? fieldName,
  ScaleSpec? scale,
  bool independent = false,
  String? scaleId,
}) {
  return fieldsEncoder<T>(
    dim: Dim.y,
    field: field,
    scaleId: scaleId,
    fieldName: fieldName,
    scale: scale,
    independent: independent,
  );
}

List<Encoder<T>> xyFields<T extends Map>(String x, String y, {ScaleSpec? xScale, ScaleSpec? yScale}) {
  return [xField<T>(x, scale: xScale), yField<T>(y, scale: yScale)];
}

Encoder<T> styleField<T extends Map>(String field, {ScaleSpec? scale}) =>
    fieldEncoder<T>(dim: Dim.style, field: field, scale: scale);

Encoder<T> colorField<T extends Map>(String field, {ColorInterpolator? lerp}) {
  ScaleSpec? spec;
  if (lerp != null) {
    spec = ScaleSpec(colorInterpolator: lerp);
  }

  return fieldEncoder<T>(dim: Dim.style, field: field, scale: spec);
}

Encoder<T> seriesField<T extends Map>(String field, {String? fieldName, ScaleSpec? scale}) {
  return fieldEncoder<T>(dim: Dim.series, field: field, fieldName: fieldName ?? field, scale: scale);
}

Encoder<T> fieldEncoder<T extends Map>({
  required Dim dim,
  required String field,
  String? fieldName,
  ScaleSpec? scale,
  String? scaleId,
  bool independent = false,
}) {
  return Encoder.of(
    dim: dim,
    fieldName: fieldName ?? field,
    scale: scale,
    scaleId: scaleId,
    independent: independent,
    accessor: (e, _) => e[field],
  );
}

Encoder<T> fieldsEncoder<T extends Map>({
  required Dim dim,
  required Iterable<String> field,
  String? fieldName,
  ScaleSpec? scale,
  String? scaleId,
  bool independent = false,
}) {
  return Encoder.of(
    dim: dim,
    fieldName: fieldName ?? field.firstOrNull,
    scale: scale,
    scaleId: scaleId,
    independent: independent,
    accessor: (e, _) => field.map((f) => e[f]).toList(),
  );
}
