import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart' hide Align, Animation;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final tooltipLineMarkerExample = ExampleItem(
  '自定义Marker',
  'assets/previews/components/tooltip/tooltip_line_marker.png',
  sourceCode: exampleSources['components/tooltip/tooltip_line_marker.dart']!,
  option: _chart(),
);

ChartOption _chart() {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  const temperatures = {
    'Tokyo': [7, 6.9, 9.5, 14.5, 18.4, 21.5, 25.2, 26.5, 23.3, 18.3, 13.9, 9.6],
    'London': [3.9, 4.2, 5.7, 8.5, 11.9, 15.2, 17, 16.6, 14.2, 10.3, 6.6, 4.8],
  };
  const xScale = ScaleSpec(type: ScaleType.band, domains: months);
  const yScale = ScaleSpec(domains: [3, 27], interval: 5, nice: false, start0: false);
  final points = ConstDataProvider<Map<String, Object?>>([]);
  const colors = {'Tokyo': Color(0xff3285f9), 'London': Color(0xff40c5c8)};
  final data = ConstDataProvider([
    for (final entry in temperatures.entries)
      for (final (i, month) in months.indexed)
        <String, Object?>{'month': month, 'city': entry.key, 'temperature': entry.value[i]},
  ]);
  final axes = <Encoder<Map<String, Object?>>>[
    xField('month', scale: xScale),
    yField('temperature', scale: yScale),
  ];
  final line = LineMark<Map<String, Object?>>(
    dataProvider: data,
    encoders: [
      ...axes,
      styleField('city', scale: const ScaleSpec(ranges: [Color(0xff3285f9), Color(0xff40c5c8)])),
    ],
  );
  final anchors = PointMark<Map<String, Object?>>(
    dataProvider: data,
    encoders: [
      ...axes,
      seriesField('city'),
      Encoder.valueOf(dim: Dim.style, value: PaintStyle.empty),
    ],
  );
  final marker = PointMark<Map<String, Object?>>(
    dataProvider: points,
    expectedStyleType: StyleType.both,
    encoders: [
      xField('x', scale: xScale),
      yField('y', scale: yScale),
      styleField('marker'),
      Encoder.valueOf(dim: Dim.width, value: 7),
      Encoder.valueOf(dim: Dim.height, value: 7),
    ],
  );
  return ChartOption(
    animation: AnimationSpec.none,
    legend: const Legend(
      maxWidth: null,
      itemBuilder: DefaultLegendItemBuilder(iconSize: Size(9, 3)),
    ),
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(title: AxisTitle('month', align: Align.center)),
          AxisSpec.ofY(
            title: AxisTitle.ofY('temperature'),
            splitLine: SplitLine(dash: [2, 3]),
          ),
        ],
      ),
    ],
    marks: [line, anchors, marker],
    toolTip: Tooltip(
      title: '',
      minWidth: 120,
      transitionDuration: Duration.zero,
      padding: const EdgeInsets.all(12),
      item: TooltipItemSpec.mapper((context, view, element, tooltip) {
        final leaf = element as LeafElement;
        final datum = leaf.datum;
        final value = datum.rowDimData(Dim.y);
        return TooltipItem(
          title: datum.rowDimData(Dim.series).toString(),
          value: value,
          desc: '$value',
          shape: ShapeSpec.circle,
          style: PaintStyle.fill(fillColor: colors[datum.rowDimData(Dim.series)]),
          element: leaf,
          markIndex: datum.markIndex,
          titleStyle: tooltip.getItemTitleStyle(context),
          descStyle: tooltip.getItemDescStyle(context),
        );
      }),
      itemBuilder: (item, _) => Text('${item.title}: ${item.desc}'),
    ),
    interactions: [
      LegendFilter(enableHover: false),
      _PreviewTooltip(anchors),
      _TooltipPoints(points),
    ],
  );
}

class _PreviewTooltip extends TooltipInteraction {
  _PreviewTooltip(this.mark)
    : super(
        shared: true,
        crosshairsX: true,
        clickLock: true,
        filter: (item) => !item.element.context.legendManager.legends.any(
          (legend) => legend.disabled && legend.displayName == item.title,
        ),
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
                  element.datum.rowDimData(Dim.x) == 'Jun' &&
                  element.datum.rowDimData(Dim.series) == 'Tokyo',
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
                fillColor: item.style.pickColor,
                strokeColor: const Color(0xffffffff),
                strokeWidth: 1.5,
              ),
            },
        ]);
      }),
    );
  }
}
