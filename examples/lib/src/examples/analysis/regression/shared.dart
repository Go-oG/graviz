import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart';

ChartOption regressionOption({
  required DataProvider<Map<String, Object?>> points,
  required DataProvider<Map<String, Object?>> line,
  required Object? Function(Map<String, Object?> row) x,
  required Object? Function(Map<String, Object?> row) y,
  ScaleSpec? xScale,
  ScaleSpec? yScale,
  bool smooth = false,
}) {
  return ChartOption(
    marks: [
      pointMark(points, x, y, xScale: xScale, yScale: yScale),
      lineMark(line, smooth: smooth),
    ],
    interactions: Interactions.basic(shared: false),
  );
}

PointMark<Map<String, Object?>> pointMark(
  DataProvider<Map<String, Object?>> dataProvider,
  Object? Function(Map<String, Object?> row) x,
  Object? Function(Map<String, Object?> row) y, {
  ScaleSpec? xScale,
  ScaleSpec? yScale,
}) {
  return PointMark<Map<String, Object?>>(
    encoders: [
      xOf((e) => x(e), scale: xScale),
      yOf((e) => y(e), scale: yScale),
      shapeValue(ShapeSpec.circle),
      ...sizeValue(4),
      styleOf((e) => const PaintStyle.fill(fillColor: Color(0xaa1677ff))),
    ],
    dataProvider: dataProvider,
  );
}

LineMark<Map<String, Object?>> lineMark(
  DataProvider<Map<String, Object?>> dataProvider, {
  bool smooth = false,
}) {
  return LineMark<Map<String, Object?>>(
    lineStyle: smooth ? MonotoneXCurve(smooth: 0.35) : const NormalLineStyle(),
    encoders: [
      xOf((e) => e['x'], fieldName: 'x'),
      yOf((e) => e['y'], fieldName: 'y'),
      styleOf((e) => const PaintStyle.stroke(strokeColor: Color(0xff30BF78), strokeWidth: 2)),
    ],
    dataProvider: dataProvider,
  );
}

const arrayPointMap = MapTransform(_asPointMap);

RegressionTransform polynomialRegression({required int order, List<double>? extent}) {
  return RegressionTransform(
    method: RegressionMethods.polynomial,
    fields: const ['x', 'y'],
    order: order,
    extent: extent,
    stepCount: 500,
  );
}

Map<String, Object?> _asPointMap(Map<String, Object?> row) {
  final value = row['key'];
  if (value is List && value.length >= 2) {
    return {'x': value[0], 'y': value[1]};
  }
  return row;
}

Object? arrayX(Map<String, Object?> row) {
  final value = row['key'];
  return value is List && value.isNotEmpty ? value[0] : null;
}

Object? arrayY(Map<String, Object?> row) {
  final value = row['key'];
  return value is List && value.length > 1 ? value[1] : null;
}
