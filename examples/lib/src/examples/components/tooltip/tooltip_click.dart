import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart' hide Align, Animation;
import 'package:graviz/graviz.dart';

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

final tooltipClickExample = ExampleItem(
  '点击提示',
  'assets/previews/components/tooltip/tooltip_click.png',
  sourceCode: exampleSources['components/tooltip/tooltip_click.dart']!,
  option: _chart(),
);

ChartOption _chart() {
  final mark = IntervalMark<Map<String, Object?>>(
    dataProvider: AssetDataProvider(asset: 'assets/data/antv/alphabet.json'),
    encoders: [
      xField('letter'),
      yField('frequency', scale: const ScaleSpec(domains: [0, .12702], nice: false, interval: .02)),
      Encoder.valueOf(
        dim: Dim.style,
        value: const PaintStyle.fill(fillColor: Color(0xff3285f9)),
      ),
    ],
  );
  return ChartOption(
    padding: const EdgeInsets.fromLTRB(16, 60, 16, 12),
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
    marks: [mark],
    toolTip: _customTooltip(),
    interactions: [_PreviewTooltip(mark)],
  );
}

String _percent(Object? value) => '${((value as num) * 100).round()}%';

class _PreviewTooltip extends TooltipInteraction {
  _PreviewTooltip(this.mark)
    : super(shared: false, crosshairsX: true, events: const [TriggerEvent.tap]);

  final Mark mark;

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
            .expand((element) => element is ElementGroup ? element.elementList : [element])
            .whereType<LeafElement>()
            .where((element) => element.datum.rowDimData(Dim.x) == 'O')
            .firstOrNull;
        if (view == null || element == null) return;
        shown = true;
        final position = view.localToGlobal(
          element.boundary.asRect.topCenter.translate(0, 1),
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

  @override
  void onTap(Context context, GestureEvent event) => onHoverUpdate(context, event);
}

Tooltip _customTooltip() => Tooltip(
  title: '',
  minWidth: 138,
  gap: const Offset(12, -110),
  transitionDuration: Duration.zero,
  padding: const EdgeInsets.all(12),
  decoration: const BoxDecoration(
    color: Color(0xffffffff),
    borderRadius: BorderRadius.all(Radius.circular(4)),
    boxShadow: [BoxShadow(color: Color(0x22000000), offset: Offset(0, 4), blurRadius: 7)],
  ),
  item: const FieldTooltipItemSpec(valueDim: Dim.y, titleDim: Dim.y),
  itemBuilder: (item, _) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        'Letter: ${item.element.datum.rowDimData(Dim.x)}',
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
      ),
      const SizedBox(height: 6),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(color: Color(0xff3285f9), shape: BoxShape.circle),
            child: SizedBox.square(dimension: 8),
          ),
          const SizedBox(width: 5),
          Text('frequency ${item.desc}', style: const TextStyle(color: Color(0xff666666))),
        ],
      ),
    ],
  ),
);
