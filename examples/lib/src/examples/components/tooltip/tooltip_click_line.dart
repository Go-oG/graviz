import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

final tooltipClickLineExample = ExampleItem(
  '点击系列图提示',
  'assets/previews/components/tooltip/tooltip_click_line.png',
  sourceCode: exampleSources['components/tooltip/tooltip_click_line.dart']!,
  option: _chart(),
);

ChartOption _chart() {
  final data = AssetDataProvider(asset: 'assets/data/antv/alphabet.json');
  final axes = <Encoder<Map<String, Object?>>>[
    xField('letter'),
    yField('frequency', scale: const ScaleSpec(domains: [0, .12702], nice: false, interval: .02)),
  ];
  final anchors = PointMark<Map<String, Object?>>(
    dataProvider: data,
    encoders: [
      ...axes,
      Encoder.valueOf(dim: Dim.style, value: PaintStyle.empty),
    ],
  );
  final mark = LineMark<Map<String, Object?>>(
    dataProvider: data,
    encoders: [
      ...axes,
      Encoder.valueOf(
        dim: Dim.style,
        value: const PaintStyle.stroke(strokeColor: Color(0xff3285f9), strokeWidth: 1.2),
      ),
    ],
  );
  return ChartOption(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
    animation: AnimationSpec.none,
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(
            title: AxisTitle("letter", align: Align.center),
            label: AxisLabel(interval: 0, padding: 4),
          ),
          AxisSpec.ofY(
            title: AxisTitle.ofY('frequency'),
            label: AxisLabel(formatter: _percent),
            splitLine: SplitLine(dash: [2, 3]),
          ),
        ],
      ),
    ],
    marks: [mark, anchors],
    toolTip: const Tooltip(
      minWidth: 118,
      item: FieldTooltipItemSpec(
        valueDim: Dim.y,
        titleDim: Dim.y,
        shape: ShapeSpec.circle,
        style: PaintStyle.fill(fillColor: Color(0xff3285f9)),
      ),
      transitionDuration: Duration.zero,
    ),
    interactions: [_PreviewTooltip(anchors)],
  );
}

String _percent(Object? value) => '${((value as num) * 100).round()}%';

class _PreviewTooltip extends TooltipInteraction {
  _PreviewTooltip(this.mark)
    : super(shared: true, crosshairsX: true, events: const [TriggerEvent.tap]);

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
            .where((element) => element.datum.rowDimData(Dim.x) == 'Q')
            .firstOrNull;
        if (view == null || element == null) return;
        shown = true;
        final position = _nearTop(
          view.coord,
          view.localToGlobal(element.boundary.boxCenter, includeScroll: true),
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

  @override
  void onTap(Context context, GestureEvent event) {
    final coord = searchCoords(context, event.position).firstOrNull;
    if (coord == null) return;
    onHoverUpdate(
      context,
      GestureEvent(
        type: GestureType.hoverMove,
        rawEvent: PointerHoverEvent(position: _nearTop(coord, event.position)),
      ),
    );
  }

  Offset _nearTop(CoordView coord, Offset position) =>
      Offset(position.dx, coord.globalOffset.dy + coord.windowBox.top + 12);
}
