import 'package:flutter/widgets.dart' hide Align, Element;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final lineElementPointMovePolarExample = ExampleItem.of(
  '雷达图-数形交互',
  'assets/previews/interaction/data/line_element_point_move_polar.gif',
  sourceCode: exampleSources['interaction/data/line_element_point_move_polar.dart']!,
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

typedef _Row = ({String item, String series, double value});

const _colors = {'a': Color(0xFF3285F5), 'b': Color(0xFF40C5C7)};
const _axisText = LabelStyle(
  textStyle: TextStyle(color: Color(0xFF969696), fontSize: 12, fontFamily: 'NotoSansSC'),
);

ChartOption _buildChart() {
  const values = {
    'a': [70.0, 60.0, 50.0, 40.0, 60.0, 70.0, 50.0, 30.0, 60.0, 50.0],
    'b': [30.0, 70.0, 60.0, 50.0, 70.0, 50.0, 40.0, 40.0, 40.0, 60.0],
  };
  const items = [
    'Design',
    'Development',
    'Marketing',
    'Users',
    'Test',
    'Language',
    'Technology',
    'Support',
    'Sales',
    'UX',
  ];
  final data = ConstDataProvider<_Row>([
    for (final entry in values.entries)
      for (var i = 0; i < entry.value.length; i++)
        (item: items[i], series: entry.key, value: entry.value[i]),
  ], idGetter: (row) => '${row.series}:${row.item}');
  final x = xOf<_Row>((row) => row.item, fieldName: 'item', scale: ScaleSpec(domains: items, ranges: [0, 0.9], bandAxisMode: BandMode.bb, innerPadding: 0));
  final y = yOf<_Row>((row) => row.value, fieldName: 'score', scale: const ScaleSpec(domains: [0, 80], nice: false, interval: 20));
  final color = styleOf<_Row>((row) => row.series, fieldName: 'type', scale: ScaleSpec(ranges: _colors.values.toList()));

  final plot = AreaMark<_Row>(
    dataProvider: data,
    animation: AnimationSpec.none,
    closed: true,
    encoders: [
      x,
      yOf<_Row>((row) => [0.0, row.value], fieldName: 'score', scale: y.scale),
      color,
      opacityValue(0.5),
    ],
  );
  final outline = LineMark<_Row>(
    dataProvider: data,
    animation: AnimationSpec.none,
    closed: true,
    encoders: [
      x,
      y,
      styleOf((row) => row.series, scaleId: 'outline', scale: ScaleSpec(
          ranges: [
            for (final color in _colors.values)
              PaintStyle.stroke(strokeColor: color, strokeWidth: 2),
          ],
        )),
    ],
  );
  return ChartOption(
    marks: [plot, outline],
    coord: [
      Polar(
        splitUseLine: true,
        outerRadius: const Num.percent(0.91),
        padding: const EdgeInsets.fromLTRB(36, 8, 36, 16),
        axisStyles: const [
          AxisSpec.ofX(
            tick: null,
            label: AxisLabel(
              inside: false,
              padding: 8,
              layout: AngleLabelLayout.tangent,
              style: _axisText,
            ),
            splitLine: SplitLine(),
          ),
          AxisSpec.ofY(
            tick: null,
            label: AxisLabel(inside: true, padding: 4, style: _axisText),
            splitLine: SplitLine(),
          ),
        ],
      ),
    ],
    theme: ChartTheme.light.copyWith(
      legendTextStyle: const LabelStyle(
        textStyle: TextStyle(color: Color(0xFF25282C), fontSize: 12, fontFamily: 'NotoSansSC'),
      ),
    ),
    legend: const Legend(icon: ShapeSpec.rect, margin: EdgeInsets.fromLTRB(15, 14, 12, 5)),
    toolTip: Tooltip(
      minWidth: 96,
      transitionDuration: Duration.zero,
      item: TooltipItemSpec.mapper((context, view, element, tooltip) {
        final leaf = element as LeafElement;
        final row = leaf.datum.origin as _Row;
        final value = data.encodedValue(leaf.datum.rowData.index, y) as num;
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
        initialHandle: (row) => row.series == 'b',
        handleStyle: (row) => PaintStyle(
          fillColor: _colors[row.series],
          strokeColor: const Color(0x660F3B42),
          strokeWidth: 1,
        ),
        axis: AxisDim.y,
        minValue: 0,
        maxValue: 80,
      ),
      TooltipInteraction(shared: true, crosshair: Crosshair.x, marks: [plot]),
    ],
  );
}

String _formatValue(num value) => value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
