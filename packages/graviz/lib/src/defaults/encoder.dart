import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

typedef ValueGetter<T> = Object? Function(T datum);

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

Encoder<T> labelField<T extends Map>(String field, {String? fieldName, ScaleSpec? scale}) =>
    fieldEncoder<T>(dim: Dim.label, field: field, fieldName: fieldName ?? field, scale: scale);

Encoder<T> shapeField<T extends Map>(String field, {String? fieldName, ScaleSpec? scale}) =>
    fieldEncoder<T>(dim: Dim.shape, field: field, fieldName: fieldName ?? field, scale: scale);

List<Encoder<T>> sizeField<T extends Map>(String field, {String? fieldName, ScaleSpec? scale}) => [
  fieldEncoder<T>(dim: Dim.width, field: field, fieldName: fieldName ?? field, scale: scale),
  fieldEncoder<T>(dim: Dim.height, field: field, fieldName: fieldName ?? field, scale: scale),
];

Encoder<T> opacityField<T extends Map>(String field, {String? fieldName, ScaleSpec? scale}) =>
    fieldEncoder<T>(dim: Dim.opacity, field: field, fieldName: fieldName ?? field, scale: scale);

Encoder<T> keyField<T extends Map>(String field) =>
    fieldEncoder<T>(dim: Dim.animationKey, field: field, fieldName: field);

///=================强类型对象编码=====================
Encoder<T> xOf<T>(
  ValueGetter<T> getter, {
  String? fieldName,
  ScaleSpec? scale,
  String? scaleId,
  bool independent = false,
}) => Encoder<T>.of(
  dim: Dim.x,
  fieldName: fieldName,
  scale: scale,
  scaleId: scaleId,
  independent: independent,
  accessor: (e, _) => getter(e),
);

Encoder<T> yOf<T>(
  ValueGetter<T> getter, {
  String? fieldName,
  ScaleSpec? scale,
  String? scaleId,
  bool independent = false,
}) => Encoder<T>.of(
  dim: Dim.y,
  fieldName: fieldName,
  scale: scale,
  scaleId: scaleId,
  independent: independent,
  accessor: (e, _) => getter(e),
);

List<Encoder<T>> xyOf<T>(
  ValueGetter<T> x,
  ValueGetter<T> y, {
  String? xName,
  String? yName,
  ScaleSpec? xScale,
  ScaleSpec? yScale,
}) => [xOf<T>(x, fieldName: xName, scale: xScale), yOf<T>(y, fieldName: yName, scale: yScale)];

Encoder<T> styleOf<T>(ValueGetter<T> getter, {String? fieldName, ScaleSpec? scale, String? scaleId}) =>
    Encoder<T>.of(dim: Dim.style, fieldName: fieldName, scale: scale, scaleId: scaleId, accessor: (e, _) => getter(e));

Encoder<T> seriesOf<T>(ValueGetter<T> getter, {String? fieldName, ScaleSpec? scale}) =>
    Encoder<T>.of(dim: Dim.series, fieldName: fieldName, scale: scale, accessor: (e, _) => getter(e));

Encoder<T> labelOf<T>(ValueGetter<T> getter, {String? fieldName}) =>
    Encoder<T>.of(dim: Dim.label, fieldName: fieldName, accessor: (e, _) => getter(e));

Encoder<T> shapeOf<T>(ValueGetter<T> getter, {ScaleSpec? scale}) =>
    Encoder<T>.of(dim: Dim.shape, scale: scale, accessor: (e, _) => getter(e));

List<Encoder<T>> sizeOf<T>(ValueGetter<T> getter, {ScaleSpec? scale}) => [
  Encoder<T>.of(dim: Dim.width, scale: scale, accessor: (e, _) => getter(e)),
  Encoder<T>.of(dim: Dim.height, scale: scale, accessor: (e, _) => getter(e)),
];

Encoder<T> opacityOf<T>(ValueGetter<T> getter, {ScaleSpec? scale}) =>
    Encoder<T>.of(dim: Dim.opacity, scale: scale, accessor: (e, _) => getter(e));

Encoder<T> keyOf<T>(ValueGetter<T> getter) => Encoder<T>.of(dim: Dim.animationKey, accessor: (e, _) => getter(e));

///=================常量编码=====================
Encoder<T> styleValue<T>(Object style) => Encoder<T>.valueOf(dim: Dim.style, value: style);

Encoder<T> colorValue<T>(Color color) => Encoder<T>.valueOf(
  dim: Dim.style,
  value: PaintStyle.fill(fillColor: color),
);

Encoder<T> strokeValue<T>(
  Color color, {
  double width = 2,
  StrokeCap strokeCap = StrokeCap.butt,
  StrokeJoin strokeJoin = StrokeJoin.miter,
}) => Encoder<T>.valueOf(
  dim: Dim.style,
  value: PaintStyle.stroke(strokeColor: color, strokeWidth: width, strokeCap: strokeCap, strokeJoin: strokeJoin),
);

List<Encoder<T>> sizeValue<T>(double size, {double? height}) => [
  Encoder<T>.valueOf(dim: Dim.width, value: size),
  Encoder<T>.valueOf(dim: Dim.height, value: height ?? size),
];

Encoder<T> widthValue<T>(double width) => Encoder<T>.valueOf(dim: Dim.width, value: width);

Encoder<T> heightValue<T>(double height) => Encoder<T>.valueOf(dim: Dim.height, value: height);

Encoder<T> labelValue<T>(String text) => Encoder<T>.valueOf(dim: Dim.label, value: text);

Encoder<T> shapeValue<T>(ShapeSpec shape) => Encoder<T>.valueOf(dim: Dim.shape, value: shape);

Encoder<T> opacityValue<T>(double opacity) => Encoder<T>.valueOf(dim: Dim.opacity, value: opacity);

List<Encoder<T>> seriesValue<T>(String name, {Object? style}) => [
  Encoder<T>.valueOf(dim: Dim.series, value: name),
  if (style != null)
    Encoder<T>.valueOf(
      dim: Dim.style,
      value: name,
      scaleId: name,
      scale: ScaleSpec(domains: [name], ranges: [style]),
    ),
];
