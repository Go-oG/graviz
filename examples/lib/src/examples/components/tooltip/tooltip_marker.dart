import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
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
      styleField('series', scale: const ScaleSpec(ranges: colors)),
    ],
  );
  final anchors = PointMark<Map<String, Object?>>(
    dataProvider: data,
    encoders: [
      xField('item', scale: xScale),
      yField('score', scale: yScale),
      seriesField('series'),
      Encoder.valueOf(dim: Dim.style, value: PaintStyle.empty),
    ],
  );
  final points = ConstDataProvider<Map<String, Object?>>([]);
  return ChartOption(
    animation: AnimationSpec.none,
    legend: const Legend(show: false),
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
          Encoder.of(
            dim: Dim.y,
            fieldName: 'score',
            accessor: (row, _) => [0, row['score']],
            scale: yScale,
          ),
          seriesField('series'),
          Encoder.of(
            dim: Dim.style,
            accessor: (row, _) => colors[row['series'] == 'a' ? 0 : 1].withValues(alpha: .5),
          ),
        ],
      ),
      line,
      anchors,
      PointMark<Map<String, Object?>>(
        dataProvider: points,
        expectedStyleType: StyleType.both,
        encoders: [
          xField('x', scale: xScale),
          yField('y', scale: yScale),
          styleField('marker'),
          Encoder.valueOf(dim: Dim.width, value: 9),
          Encoder.valueOf(dim: Dim.height, value: 9),
        ],
      ),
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
    interactions: [_PreviewTooltip(anchors), _TooltipPoints(points)],
  );
}

const _gridStyle = PaintStyle.stroke(strokeColor: Color(0xffe9eaec));
const _grid = SplitLine(s1: _gridStyle, s2: _gridStyle);
const _dash = PaintStyle.stroke(strokeColor: Color(0xffee7272));

class _PreviewTooltip extends TooltipInteraction {
  _PreviewTooltip(this.mark)
    : super(
        shared: true,
        crosshairs: true,
        clickLock: true,
        filter: (item) => identical(item.mark, mark),
        indicators: const [
          Indicator(axisDim: AxisDim.x, label: LabelStyle(show: false), dash: [4, 4], style: _dash),
          Indicator(axisDim: AxisDim.y, label: LabelStyle(show: false), dash: [4, 4], style: _dash),
        ],
      );

  final Mark mark;

  @override
  Iterable<MarkView> markViewsOfCoord(CoordView coord) =>
      super.markViewsOfCoord(coord).where((view) => identical(view.mark, mark));

  @override
  void onInit(Context context) {
    super.onInit(context);
    var shown = false;
    addDispose(
      context.listenerEvent<LifecycleEvent>((event) {
        if (shown || event.type != LifecycleType.afterRender) return;
        final view = context.viewManager.markViewMap[mark];
        final element = view
            ?.getAllElements()
            .whereType<LeafElement>()
            .where(
              (element) =>
                  element.datum.rowDimData(Dim.x) == 'Development' &&
                  element.datum.rowDimData(Dim.series) == 'b',
            )
            .firstOrNull;
        if (view == null || element == null) return;
        shown = true;
        final position = view.localToGlobal(element.boundary.boxCenter, includeScroll: true);
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (isDisposed) return;
          onHoverUpdate(
            context,
            GestureEvent(
              type: GestureType.hoverMove,
              rawEvent: PointerHoverEvent(position: position),
            ),
          );
        });
      }),
    );
  }
}

class _TooltipPoints extends Interaction {
  _TooltipPoints(this.data) : super(events: const []);

  final ConstDataProvider<Map<String, Object?>> data;

  @override
  void onInit(Context context) {
    super.onInit(context);
    if (data.isNotEmpty) data.setData(const []);
    Object? active;
    addDispose(
      context.listenerEvent<TooltipEvent>((event) {
        if (event.op == TooltipOp.hide) {
          if (active != null) data.setData(const []);
          active = null;
          return;
        }
        if (event.items.isEmpty) return;
        final x = event.items.first.element.datum.rowDimData(Dim.x);
        if (x == active) return;
        active = x;
        data.setData([
          for (final item in event.items)
            {
              'x': x,
              'y': item.element.datum.rowDimData(Dim.y),
              'marker': PaintStyle(
                fillColor: const Color(0xffffffff),
                strokeColor: item.style.pickColor,
                strokeWidth: 1.5,
              ),
            },
        ]);
      }),
    );
  }
}
