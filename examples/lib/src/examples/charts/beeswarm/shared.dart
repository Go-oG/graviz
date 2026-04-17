import 'package:flutter/painting.dart';
import 'package:flutter/widgets.dart' show LayoutBuilder, WidgetBuilder;
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

const _colors = [
  Color(0xFF1684F5),
  Color(0xFF03BCBD),
  Color(0xFFF1874E),
  Color(0xFFCC79F4),
  Color(0xFF7964EA),
  Color(0xFF68BC38),
];

const _symbols = <ShapeSpec>[
  ShapeSpec.circle,
  ShapeSpec.prism,
  PositiveShapeSpec(sideCount: 6, rotate: Angle.degrees(30)),
  ShapeSpec.rect,
  PositiveShapeSpec(sideCount: 3, rotate: Angle.degrees(90)),
  ShapeSpec.triangle,
];

const _axis = AxisLabel(
  padding: 5,
  style: LabelStyle(
    textStyle: TextStyle(fontFamily: 'NotoSansSC', fontSize: 12, color: Color(0xFF92979D)),
  ),
);
const _rule = PaintStyle.stroke(strokeColor: Color(0xFFE9EBEE), strokeWidth: 0.6);
const _grid = SplitLine(dash: [3, 3], s1: _rule, s2: _rule);
const _tick = AxisTick(
  inside: false,
  tick: MainTick(
    length: 4,
    style: PaintStyle.stroke(strokeColor: Color(0xFFA4A8AD), strokeWidth: 0.7),
  ),
);

WidgetBuilder beeswarmBuilder(
  List<Map<String, Object?>> data, {
  bool transposed = false,
  bool variedShapes = false,
}) {
  late final regular = _beeswarmChart(data, transposed, variedShapes);
  late final compact = _beeswarmChart(data, transposed, variedShapes, compact: true);
  return (_) => LayoutBuilder(
    builder: (_, constraints) {
      final narrow = constraints.maxWidth < 500 || constraints.maxHeight < 440;
      return Chart(narrow ? compact : regular);
    },
  );
}

ChartOption _beeswarmChart(
  List<Map<String, Object?>> data,
  bool transposed,
  bool variedShapes, {
  bool compact = false,
}) {
  final simple = !transposed && !variedShapes;
  final markerScale = compact ? 0.6 : 1.0;
  final groups = {for (final row in data) row['x'] as String}.toList();
  final colors = _colors.take(groups.length).toList();
  final styles = [
    for (final color in colors)
      if (variedShapes)
        PaintStyle.stroke(strokeColor: color, strokeWidth: 0.85)
      else
        PaintStyle.fill(fillColor: color),
  ];
  final valueScale = ScaleSpec(
    domains: simple ? const [-1, 10.6] : (transposed ? const [0, 250] : const [0, 300]),
    splitCount: simple ? 6 : (transposed ? 5 : 6),
    interval: simple ? 2 : 50,
    nice: false,
    start0: false,
  );

  return ChartOption(
    padding: const EdgeInsets.fromLTRB(12, 10, 17, 9),
    coord: [
      Cartesian(
        transposed: transposed,
        axisStyles: const [
          AxisSpec.ofX(label: _axis, tick: _tick),
          AxisSpec.ofY(label: _axis, tick: _tick, splitLine: _grid),
        ],
      ),
    ],
    marks: [
      PointMark<Map<String, Object?>>(
        encoders: [
          Encoder.of(
            dim: Dim.x,
            fieldName: '分组',
            accessor: (row, _) => row['x'],
            scale: ScaleSpec(
              type: ScaleType.band,
              domains: groups,
              outerPadding: compact ? 0.2 : 0,
            ),
          ),
          Encoder.of(
            dim: Dim.y,
            fieldName: '数值',
            accessor: (row, _) => row['y'],
            scale: valueScale,
          ),
          Encoder.of(
            dim: Dim.style,
            accessor: (row, _) => row['x'],
            scale: ScaleSpec(type: ScaleType.ordinal, domains: groups, ranges: styles),
          ),
          if (variedShapes)
            Encoder.of(
              dim: Dim.shape,
              accessor: (row, _) => row['x'],
              scale: ScaleSpec(type: ScaleType.ordinal, domains: groups, ranges: _symbols),
            ),
          for (final dim in [Dim.width, Dim.height])
            if (simple)
              Encoder.valueOf(dim: dim, value: 7 * markerScale)
            else
              Encoder.of(
                dim: dim,
                accessor: (row, _) => row['y'],
                scale: ScaleSpec(
                  type: ScaleType.linear,
                  ranges: [4 * markerScale, 12 * markerScale],
                ),
              ),
          Encoder.of(dim: Dim.animationKey, accessor: (_, index) => index),
        ],
        dataProvider: ConstDataProvider(data),
        expectedStyleType: variedShapes ? StyleType.side : StyleType.fill,
        transforms: const [
          ForceCollideMarkTransform(mainAxis: AxisDim.y, padding: 0.45, mainAxisStrength: 2.5),
        ],
        tooltip: const Tooltip(
          item: FieldTooltipItemSpec(titleDim: Dim.y, valueDim: Dim.y),
        ),
      ),
    ],
    legend: Legend(
      type: LegendType.discrete,
      align: simple ? Align.center : Align.start,
      hGap: 11,
      margin: const EdgeInsets.only(bottom: 5),
      itemBuilder: DefaultLegendItemBuilder(
        iconSize: const Size(8, 8),
        itemGap: 6,
        iconFun: (key) =>
            variedShapes ? _symbols[groups.indexOf(key.value as String)] : ShapeSpec.circle,
      ),
    ),
    theme: ChartTheme.light.copyWith(
      legendTextStyle: const LabelStyle(
        textStyle: TextStyle(fontFamily: 'NotoSansSC', fontSize: 12, color: Color(0xFF2B3038)),
      ),
    ),
    interactions: [ElementHighlight(), TooltipInteraction()],
  );
}
