import 'package:flutter/widgets.dart' hide Align;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final pieElementPointMoveExample = ExampleItem.of(
  '饼图-数形交互',
  'assets/previews/interaction/data/pie_element_point_move.gif',
  sourceCode: exampleSources['interaction/data/pie_element_point_move.dart']!,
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

typedef _Slice = ({String name, double share});

const _colors = {
  '事例一': Color(0xFF368AFF),
  '事例二': Color(0xFF44CCCD),
  '事例三': Color(0xFFF39260),
  '事例四': Color(0xFFD985F8),
  '事例五': Color(0xFF806DF9),
};

ChartOption _buildChart() {
  final data = ConstDataProvider<_Slice>(const [
    (name: '事例一', share: 40),
    (name: '事例二', share: 21),
    (name: '事例三', share: 17),
    (name: '事例四', share: 13),
    (name: '事例五', share: 9),
  ], idGetter: (slice) => slice.name);
  final angle = yOf<_Slice>((row) => row.share, fieldName: '占比', scale: const ScaleSpec(domains: [0, 100], nice: false));
  const stack = [StackMarkTransform(groupBy: [])];
  final slices = IntervalMark<_Slice>(
    dataProvider: data,
    animation: AnimationSpec.none,
    transforms: stack,
    stateResolver: (states) => states?.contains(NodeState.active) == true
        ? const ColorMatrixFilter(ColorFilter.mode(Color(0x32FFFFFF), BlendMode.srcATop))
        : null,
    encoders: [
      angle,
      styleOf((row) => row.name, fieldName: '事例', scale: ScaleSpec(ranges: _colors.values.toList())),
    ],
  );
  return ChartOption(
    marks: [slices],
    coord: [
      Theta(
        outerRadius: const Num.percent(0.80),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        axisStyles: noneAxes,
      ),
    ],
    legend: const Legend(icon: ShapeSpec.rect, margin: EdgeInsets.fromLTRB(15, 14, 12, 5)),
    theme: ChartTheme.light.copyWith(
      legendTextStyle: const LabelStyle(
        textStyle: TextStyle(color: Color(0xFF25282C), fontSize: 12, fontFamily: 'NotoSansSC'),
      ),
    ),
    toolTip: Tooltip(
      minWidth: 106,
      transitionDuration: Duration.zero,
      item: TooltipItemSpec.mapper((context, view, element, tooltip) {
        final leaf = element as LeafElement;
        final row = leaf.datum.origin as _Slice;
        final value = data.encodedValue(leaf.datum.rowData.index, angle) as num;
        final share = value.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
        return TooltipItem(
          element: leaf,
          markIndex: leaf.datum.markIndex,
          title: row.name,
          value: value,
          desc: '$share%',
          shape: ShapeSpec.circle,
          style: PaintStyle.fill(fillColor: _colors[row.name]),
          titleStyle: context.option.theme.legendTextStyle.textStyle,
          descStyle: tooltip.getItemDescStyle(context),
        );
      }),
    ),
    interactions: [
      PointDragEditInteraction<_Slice>(
        marks: [slices],
        autoHandles: true,
        keepHandles: true,
        handleSize: 11,
        initialHandle: (row) => row.name == '事例二',
        handleStyle: (row) => PaintStyle(
          fillColor: _colors[row.name],
          strokeColor: const Color(0xE6FFFFFF),
          strokeWidth: 1,
        ),
        axis: AxisDim.y,
      ),
      ElementHighlight(),
      TooltipInteraction(marks: [slices]),
    ],
  );
}
