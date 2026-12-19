import 'package:flutter/widgets.dart' hide Align, Element;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final areaNormalizeYElementPointMoveExample = ExampleItem.of(
  '面积图-百分比堆叠-数形交互',
  'assets/previews/interaction/data/area_normalize_y_element_point_move.gif',
  sourceCode: exampleSources['interaction/data/area_normalize_y_element_point_move.dart']!,
  builder: (_) => const _Example(),
);

class _Example extends StatefulWidget {
  const _Example();

  @override
  State<_Example> createState() => _ExampleState();
}

class _ExampleState extends State<_Example> {
  late final _option = _buildChart();

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: const Color(0xFFFFFFFF), child: Chart(_option));
}

typedef _Row = ({int year, String series, double value});

const _colors = {
  'type1': Color(0xFF4296FF),
  'type2': Color(0xFF4DD1D0),
  'type3': Color(0xFFF39A67),
};
const _axisText = LabelStyle(
  textStyle: TextStyle(color: Color(0xFF969696), fontSize: 12, fontFamily: 'NotoSansSC'),
);
const _axisTitle = LabelStyle(
  textStyle: TextStyle(color: Color(0xFF25282C), fontSize: 12, fontFamily: 'NotoSansSC'),
);

ChartOption _buildChart() {
  const values = {
    'type1': [3.0, 4.0, 3.5, 5.0, 4.9, 2.0, 7.0, 11.0, 13.0],
    'type2': [6.0, 1.0, 4.0, 9.0, 1.9, 5.0, 4.0, 6.0, 15.0],
    'type3': [6.0, 1.0, 4.0, 9.0, 1.9, 5.0, 4.0, 6.0, 15.0],
  };
  final data = ConstDataProvider<_Row>([
    for (final entry in values.entries)
      for (var i = 0; i < entry.value.length; i++)
        (year: 1991 + i, series: entry.key, value: entry.value[i]),
  ], idGetter: (row) => '${row.series}:${row.year}');
  final x = xOf<_Row>((row) => row.year, fieldName: 'year', scale: const ScaleSpec(domains: [1991, 1999], nice: false, tickMethod: _YearTicks()));
  final y = yOf<_Row>((row) => row.value, fieldName: 'value', scale: const ScaleSpec(domains: [0, 1], nice: false, interval: 0.2));
  final color = styleOf<_Row>((row) => row.series, fieldName: 'type', scale: ScaleSpec(ranges: _colors.values.toList()));
  const transforms = [StackMarkTransform(), NormalizeMarkTransform()];
  final plot = AreaMark<_Row>(
    dataProvider: data,
    animation: AnimationSpec.none,
    transforms: transforms,
    encoders: [x, y, color],
  );

  return ChartOption(
    marks: [plot],
    composition: SpaceLayer(
      children: [
        LayerItem(
          child: CoordComposition('plot'),
          margin: const EdgeInsets.fromLTRB(16, 10, 16, 18),
        ),
      ],
    ),
    coord: [
      Cartesian(
        id: 'plot',
        axisStyles: const [
          AxisSpec.ofX(
            title: AxisTitle('year', align: Align.center, labelStyle: _axisTitle),
            label: AxisLabel(
              padding: 4,
              style: _axisText,
              formatter: _yearLabel,
              interval: 0,
              showMinLabel: true,
              showMaxLabel: true,
            ),
            tick: AxisTick(inside: false, tick: MainTick(length: 4)),
          ),
          AxisSpec.ofY(
            title: AxisTitle.ofY('value', labelStyle: _axisTitle),
            label: AxisLabel(padding: 4, style: _axisText),
            tick: AxisTick(inside: false, tick: MainTick(length: 4)),
            splitLine: SplitLine(dash: [3, 4]),
          ),
        ],
      ),
    ],
    theme: ChartTheme.light.copyWith(
      legendTextStyle: const LabelStyle(
        textStyle: TextStyle(color: Color(0xFF25282C), fontSize: 12, fontFamily: 'NotoSansSC'),
      ),
    ),
    legend: const Legend(icon: ShapeSpec.rect, margin: EdgeInsets.fromLTRB(15, 14, 12, 7)),
    toolTip: Tooltip(
      minWidth: 96,
      transitionDuration: Duration.zero,
      item: TooltipItemSpec.mapper((context, view, element, tooltip) {
        final leaf = element as LeafElement;
        final row = leaf.datum.origin as _Row;
        final value =
            (leaf.datum.rowDimData(Dim.y1) as num) - (leaf.datum.rowDimData(Dim.y0) as num);
        return TooltipItem(
          element: leaf,
          markIndex: leaf.datum.markIndex,
          titleStyle: tooltip.getTitleStyle(context),
          descStyle: tooltip.getItemDescStyle(context),
          title: row.series,
          value: value,
          desc: _formatValue(value),
          shape: ShapeSpec.circle,
          style: PaintStyle.fill(fillColor: _colors[row.series]),
        );
      }),
    ),
    interactions: [
      PointDragEditInteraction<_Row>(
        marks: [plot],
        autoHandles: true,
        keepHandles: true,
        handleSize: 11,
        initialHandle: (row) => row.series == 'type2',
        handleStyle: (row) => PaintStyle(
          fillColor: _colors[row.series],
          strokeColor: const Color(0x660F3B42),
          strokeWidth: 1,
        ),
        axis: AxisDim.y,
      ),
      TooltipInteraction(shared: true, crosshair: Crosshair.x, marks: [plot]),
    ],
  );
}

String? _yearLabel(Object? value) => value is num ? value.toStringAsFixed(0) : null;

String _formatValue(num value) => value.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');

class _YearTicks implements TickMethod {
  const _YearTicks();

  @override
  List<num> ticks(num start, num stop, [int? count, TickOption? options]) => [
    for (var year = start.ceil(); year <= stop; year++) year,
  ];
}
