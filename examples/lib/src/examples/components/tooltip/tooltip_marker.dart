import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final tooltipMarkerExample = ExampleItem(
  '空心提示点',
  'assets/previews/components/tooltip/tooltip_marker.png',
  sourceCode: exampleSources['components/tooltip/tooltip_marker.dart']!,
  option: _chart(),
);

ChartOption _chart() {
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
  const scores = {
    'a': [70, 60, 50, 40, 60, 70, 50, 30, 60, 50],
    'b': [30, 70, 60, 50, 70, 50, 40, 40, 40, 60],
  };
  final data = ConstDataProvider([
    for (final entry in scores.entries)
      for (final (index, item) in items.indexed)
        {'item': item, 'series': entry.key, 'score': entry.value[index]},
  ]);
  const xScale = ScaleSpec(domains: items, innerPadding: 0, bandAxisMode: BandMode.bb);
  const yScale = ScaleSpec(domains: [0, 80], interval: 20, nice: false);
  const colors = [Color(0xff3285f9), Color(0xff1bc0c8)];
  final line = LineMark<Map<String, Object?>>(
    dataProvider: data,
    closed: true,
    encoders: [
      xField('item', scale: xScale),
      yField('score', scale: yScale),
      seriesField('series'),
      styleField('series', scale: const ScaleSpec(ranges: colors)),
    ],
  );
  return ChartOption(
    animation: AnimationSpec.none,
    legend: Legend.none,
    coord: [
      Polar(
        outerRadius: const Num.percent(.85),
        splitUseLine: true,
        axisStyles: const [
          AxisSpec.ofX(
            tick: null,
            label: AxisLabel(layout: AngleLabelLayout.tangent),
            splitLine: _grid,
          ),
          AxisSpec.ofY(tick: null, label: AxisLabel(inside: true), splitLine: _grid),
        ],
      ),
    ],
    marks: [
      AreaMark<Map<String, Object?>>(
        dataProvider: data,
        closed: true,
        encoders: [
          xField('item', scale: xScale),
          yOf((row) => [0, row['score']], fieldName: 'score', scale: yScale),
          seriesField('series'),
          styleOf((row) => colors[row['series'] == 'a' ? 0 : 1].withValues(alpha: .5)),
        ],
      ),
      line,
    ],
    toolTip: Tooltip(
      minWidth: 140,
      transitionDuration: Duration.zero,
      item: TooltipItemSpec.mapper((context, view, element, tooltip) {
        final leaf = element as LeafElement;
        final datum = leaf.datum;
        final value = datum.rowDimData(Dim.y);
        return TooltipItem(
          title: datum.rowDimData(Dim.series).toString(),
          value: value,
          desc: '$value',
          shape: ShapeSpec.circle,
          style: PaintStyle.fill(fillColor: colors[datum.rowDimData(Dim.series) == 'a' ? 0 : 1]),
          element: leaf,
          markIndex: datum.markIndex,
          titleStyle: tooltip.getItemTitleStyle(context),
          descStyle: tooltip.getItemDescStyle(context),
        );
      }),
    ),
    interactions: [
      TooltipInteraction(
        shared: true,
        crosshair: Crosshair.all,
        clickLock: true,
        initialTarget: TooltipTarget.where(
          (datum) =>
              datum.rowDimData(Dim.x) == 'Development' && datum.rowDimData(Dim.series) == 'b',
        ),
        activeMarker: true,
        marks: [line],
        markerRadius: 4.5,
        indicators: const [
          Indicator(axisDim: AxisDim.x, label: LabelStyle.hidden, dash: [4, 4], style: _dash),
          Indicator(axisDim: AxisDim.y, label: LabelStyle.hidden, dash: [4, 4], style: _dash),
        ],
      ),
    ],
  );
}

const _gridStyle = PaintStyle.stroke(strokeColor: Color(0xffe9eaec));
const _grid = SplitLine(s1: _gridStyle, s2: _gridStyle);
const _dash = PaintStyle.stroke(strokeColor: Color(0xffee7272));
