import 'package:flutter/widgets.dart' hide Align;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final barNormalizeYElementPointMoveExample = ExampleItem.of(
  '条形图-百分比堆叠-数形交互',
  'assets/previews/interaction/data/bar_normalize_y_element_point_move.gif',
  sourceCode: exampleSources['interaction/data/bar_normalize_y_element_point_move.dart']!,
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

typedef _Row = ({String month, String city, double value});

const _colors = {'London': Color(0xFF368AFF), 'Berlin': Color(0xFF44CCCD)};
const _axisText = LabelStyle(
  textStyle: TextStyle(color: Color(0xFF969696), fontSize: 12, fontFamily: 'NotoSansSC'),
);
const _axisTitle = LabelStyle(
  textStyle: TextStyle(color: Color(0xFF25282C), fontSize: 12, fontFamily: 'NotoSansSC'),
);

ChartOption _buildChart() {
  const months = ['Jan.', 'Feb.', 'Mar.', 'Apr.', 'May', 'Jun.', 'Jul.', 'Aug.'];
  const rainfall = {
    'London': [18.9, 28.8, 39.3, 81.4, 47.0, 20.3, 24.0, 35.6],
    'Berlin': [12.4, 23.2, 34.5, 99.7, 52.6, 35.5, 37.4, 42.4],
  };
  final data = ConstDataProvider<_Row>([
    for (final entry in rainfall.entries)
      for (var i = 0; i < months.length; i++)
        (month: months[i], city: entry.key, value: entry.value[i]),
  ], idGetter: (row) => '${row.city}:${row.month}');
  final x = xOf<_Row>((row) => row.month, fieldName: '月份', scale: const ScaleSpec(
      domains: ['May', 'Mar.', 'Jun.', 'Jul.', 'Jan.', 'Feb.', 'Aug.', 'Apr.'],
      innerPadding: 0.1,
    ));
  final y = yOf<_Row>((row) => row.value, fieldName: '月均降雨量', scale: const ScaleSpec(domains: [0, 1], interval: 0.2, nice: false));
  const transforms = [StackMarkTransform(), NormalizeMarkTransform()];
  final intervals = IntervalMark<_Row>(
    dataProvider: data,
    animation: AnimationSpec.none,
    transforms: transforms,
    stateResolver: (states) => states?.contains(NodeState.active) == true
        ? const ColorMatrixFilter(ColorFilter.mode(Color(0x32FFFFFF), BlendMode.srcATop))
        : null,
    encoders: [
      x,
      y,
      styleOf((row) => row.city, fieldName: '城市', scale: ScaleSpec(ranges: _colors.values.toList())),
    ],
  );
  return ChartOption(
    marks: [intervals],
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
        transposed: true,
        axisStyles: const [
          AxisSpec.ofX(
            title: AxisTitle.ofY('月份', align: Align.center, labelStyle: _axisTitle),
            label: AxisLabel(padding: 4, style: _axisText),
            tick: AxisTick(inside: false, tick: MainTick(length: 4)),
          ),
          AxisSpec.ofY(
            title: AxisTitle('月均降雨量', align: Align.center, labelStyle: _axisTitle),
            label: AxisLabel(padding: 4, style: _axisText),
            tick: AxisTick(inside: false, tick: MainTick(length: 4)),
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
      minWidth: 106,
      transitionDuration: Duration.zero,
      item: TooltipItemSpec.mapper((context, view, element, tooltip) {
        final leaf = element as LeafElement;
        final row = leaf.datum.origin as _Row;
        final value =
            (leaf.datum.rowDimData(Dim.y1) as num) - (leaf.datum.rowDimData(Dim.y0) as num);
        return TooltipItem(
          element: leaf,
          markIndex: leaf.datum.markIndex,
          title: '月均降雨量',
          value: value,
          desc: value.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), ''),
          titleStyle: _axisTitle.textStyle,
          descStyle: tooltip.getItemDescStyle(context),
          shape: ShapeSpec.circle,
          style: PaintStyle.fill(fillColor: _colors[row.city]),
        );
      }),
    ),
    interactions: [
      PointDragEditInteraction<_Row>(
        marks: [intervals],
        autoHandles: true,
        keepHandles: true,
        handleSize: 11,
        initialHandle: (row) => row.city == 'London' && row.month == 'Jun.',
        handleStyle: (row) => PaintStyle(
          fillColor: _colors[row.city],
          strokeColor: const Color(0xE6FFFFFF),
          strokeWidth: 1,
        ),
        axis: AxisDim.y,
      ),
      ElementHighlight(),
      TooltipInteraction(marks: [intervals]),
    ],
  );
}
