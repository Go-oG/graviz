import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart' hide Align, Animation;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final tooltipTwoExample = ExampleItem(
  '两个Tooltip',
  'assets/previews/components/tooltip/tooltip_two.png',
  sourceCode: exampleSources['components/tooltip/tooltip_two.dart']!,
  option: _chart(),
);

ChartOption _chart() {
  const times = ['16', '18', '20', '22', '00', '02', '04', '06', '08', '10', '12'];
  const values = {
    'north': [0, 7, 6, 9, 5, 8, 6, 7, 9, 6, 5],
    'south': [0, -8, -7, -8, -7, -5, -7, -8, -9, -9, -9],
  };
  final data = ConstDataProvider([
    for (final entry in values.entries)
      for (final (index, time) in times.indexed)
        {'time': time, 'side': entry.key, 'value': entry.value[index]},
  ]);
  const xScale = ScaleSpec(type: ScaleType.band, domains: times);
  const yScale = ScaleSpec(domains: [-9, 9], interval: 5, nice: false);
  final areas = AreaMark<Map<String, Object?>>(
    dataProvider: data,
    lineStyle: const MonotoneXCurve(smooth: .6),
    encoders: [
      xField('time', scale: xScale),
      Encoder.of(
        dim: Dim.y,
        fieldName: 'value',
        accessor: (row, _) => [0, row['value']],
        scale: yScale,
      ),
      styleField('side', scale: const ScaleSpec(ranges: _colors)),
    ],
  );
  final anchors = PointMark<Map<String, Object?>>(
    dataProvider: data,
    encoders: [
      xField('time', scale: xScale),
      yField('value', scale: yScale),
      seriesField('side'),
      Encoder.valueOf(dim: Dim.style, value: PaintStyle.empty),
    ],
  );
  final points = ConstDataProvider<Map<String, Object?>>([]);
  return ChartOption(
    animation: AnimationSpec.none,
    legend: Legend(
      maxWidth: null,
      icon: ShapeSpec.rect,
      itemBuilder: DefaultLegendItemBuilder(
        iconSize: const Size(9, 3),
        iconStyle: (key, _) => PaintStyle.fill(fillColor: _colors[key.value == 'north' ? 0 : 1]),
      ),
    ),
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(label: AxisLabel(interval: 0)),
          AxisSpec.ofY(
            title: AxisTitle.ofY('north'),
            splitLine: SplitLine(dash: [2, 3]),
          ),
        ],
      ),
    ],
    marks: [
      areas,
      anchors,
      PointMark<Map<String, Object?>>(
        dataProvider: points,
        expectedStyleType: StyleType.both,
        encoders: [
          xField('x', scale: xScale),
          yField('y', scale: yScale),
          styleField('marker'),
          Encoder.valueOf(dim: Dim.width, value: 7),
          Encoder.valueOf(dim: Dim.height, value: 7),
        ],
      ),
    ],
    toolTip: Tooltip(
      title: '',
      minWidth: 110,
      gap: const Offset(10, -62),
      padding: const EdgeInsets.all(7),
      transitionDuration: Duration.zero,
      decoration: const BoxDecoration(),
      item: TooltipItemSpec.mapper((context, view, element, tooltip) {
        final leaf = element as LeafElement;
        final datum = leaf.datum;
        final value = datum.rowDimData(Dim.y);
        return TooltipItem(
          title: datum.rowDimData(Dim.series).toString(),
          value: value,
          desc: '$value',
          shape: ShapeSpec.circle,
          style: PaintStyle.fill(
            fillColor: _colors[datum.rowDimData(Dim.series) == 'north' ? 0 : 1],
          ),
          element: leaf,
          markIndex: datum.markIndex,
          titleStyle: tooltip.getItemTitleStyle(context),
          descStyle: tooltip.getItemDescStyle(context),
        );
      }),
      itemBuilder: _card,
    ),
    interactions: [
      LegendFilter(enableHover: false),
      _PreviewTooltip(anchors),
      _TooltipPoints(points),
    ],
  );
}

const _colors = [Color(0xff578ff0), Color(0xff74cdd0)];

Widget _card(TooltipItem item, int index) => Container(
  margin: EdgeInsets.only(bottom: index == 0 ? 8 : 0),
  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
  decoration: const BoxDecoration(
    color: Color(0xffffffff),
    borderRadius: BorderRadius.all(Radius.circular(4)),
    boxShadow: [BoxShadow(color: Color(0x24000000), blurRadius: 5, offset: Offset(0, 2))],
  ),
  child: Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('${item.element.datum.rowDimData(Dim.x)}'),
      const SizedBox(height: 4),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(shape: BoxShape.circle, color: item.style.pickColor),
            child: const SizedBox.square(dimension: 7),
          ),
          const SizedBox(width: 4),
          SizedBox(width: 45, child: Text(item.title)),
          Text(item.desc),
        ],
      ),
    ],
  ),
);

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
                  element.datum.rowDimData(Dim.x) == '22' &&
                  element.datum.rowDimData(Dim.series) == 'north',
            )
            .firstOrNull;
        if (view == null || element == null) return;
        shown = true;
        final position = view.localToGlobal(
          Offset(element.boundary.boxCenter.dx, view.coord.windowBox.center.dy),
          includeScroll: true,
        );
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
