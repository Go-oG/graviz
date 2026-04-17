import 'package:material_ui/material_ui.dart' hide Align;
import 'package:graviz/graviz.dart';

const _measureLabelStyle = LabelStyle(
  textStyle: TextStyle(color: Color(0xff333333), fontSize: 13),
  textAlign: TextAlign.left,
);

ChartOption bulletChart({
  required List<Map<String, Object?>> ranges,
  required List<Map<String, Object?>> measures,
  required List<Map<String, Object?>> targets,
  required PaintStyle Function(Map<String, Object?> e, int i) rangeStyle,
  required PaintStyle Function(Map<String, Object?> e, int i) measureStyle,
  required PaintStyle Function(Map<String, Object?> e, int i) targetStyle,
  String Function(Map<String, Object?> e, int i)? rangeName,
  String Function(Map<String, Object?> e, int i)? measureName,
  String Function(Map<String, Object?> e, int i)? targetName,
  Legend? legend,
  bool sharedTooltip = false,
  double targetWidth = 1,
}) {
  return ChartOption(
    marks: [
      _barLayer(
        ranges,
        valueField: 'ranges',
        maxHeight: 30,
        style: rangeStyle,
        seriesName: rangeName,
      ),
      _barLayer(
        measures,
        valueField: 'measures',
        maxHeight: 20,
        style: measureStyle,
        seriesName: measureName,
        label: _measureLabel('measures'),
      ),
      _targetLayer(targets, width: targetWidth, style: targetStyle, seriesName: targetName),
    ],
    coord: [
      Cartesian(
        padding: const EdgeInsets.fromLTRB(40, 16, 32, 16),
        axisStyles: const [
          AxisSpec.ofX(splitLine: SplitLine(dash: [4, 4])),
          AxisSpec.ofY(tick: null),
        ],
      ),
    ],
    legend: legend,
  );
}

IntervalMark<Map<String, Object?>> _barLayer(
  List<Map<String, Object?>> data, {
  required String valueField,
  required double maxHeight,
  required PaintStyle Function(Map<String, Object?> e, int i) style,
  String Function(Map<String, Object?> e, int i)? seriesName,
  DataLabel? label,
}) {
  return IntervalMark<Map<String, Object?>>(
    encoders: [
      Encoder.of(dim: Dim.y, fieldName: 'title', accessor: (e, _) => e['title']),
      Encoder.of(
        dim: Dim.x,
        accessor: (e, _) => e[valueField],
        scale: const ScaleSpec(domains: [0, 100], nice: false),
      ),
      Encoder.valueOf(dim: Dim.maxHeight, value: maxHeight),
      Encoder.of(dim: Dim.style, fieldName: '', accessor: style),
      if (seriesName != null) Encoder.of(dim: Dim.series, fieldName: '', accessor: seriesName),
    ],
    dataProvider: ConstDataProvider(data),
    label: label,
  );
}

Mark<Map<String, Object?>> _targetLayer(
  List<Map<String, Object?>> data, {
  required double width,
  required PaintStyle Function(Map<String, Object?> e, int i) style,
  String Function(Map<String, Object?> e, int i)? seriesName,
}) {
  return PointMark<Map<String, Object?>>(
    encoders: [
      Encoder.of(dim: Dim.y, accessor: (e, _) => e['title']),
      Encoder.of(
        dim: Dim.x,
        accessor: (e, _) {
          final target = e['target'];
          if (target is! num) {
            return null;
          }
          return target;
        },
        scale: const ScaleSpec(domains: [0, 100], nice: false),
      ),
      Encoder.valueOf(dim: Dim.height, value: 30),
      Encoder.valueOf(dim: Dim.width, value: width),
      Encoder.valueOf(value: ShapeSpec.rect, dim: Dim.shape),
      Encoder.of(dim: Dim.style, accessor: style),
      if (seriesName != null) Encoder.of(dim: Dim.series, fieldName: '', accessor: seriesName),
    ],
    dataProvider: ConstDataProvider(data),
  );
}

DataLabel _measureLabel(String field) {
  return DataLabel(
    position: (e) => LabelPosition.centerRight,
    offset: (e) => const Offset(5, 0),
    style: (e) => _measureLabelStyle,
    text: (element) {
      if (element is! LeafElement) {
        return null;
      }
      final value = element.datum.origin;
      if (value is! Map<String, Object?>) {
        return null;
      }
      return LabelData([LabelItem(value[field].toString())]);
    },
  );
}
