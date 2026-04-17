import 'dart:convert';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart' hide Align;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final getDataByXyExample = ExampleItem.of(
  '通过点获取数据',
  'assets/previews/interaction/event/get_data_by_xy.png',
  sourceCode: exampleSources['interaction/event/get_data_by_xy.dart']!,
  builder: (_) => const _Example(),
);

class _Example extends StatefulWidget {
  const _Example();
  @override
  State<_Example> createState() => _ExampleState();
}

class _ExampleState extends State<_Example> {
  final _readout = ValueNotifier('');
  late final _option = _build();
  @override
  void dispose() {
    _readout.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0xFFFFFFFF),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ValueListenableBuilder(
          valueListenable: _readout,
          builder: (context, text, _) => Container(
            margin: const EdgeInsets.fromLTRB(14, 10, 14, 0),
            padding: const EdgeInsets.all(12),
            color: const Color(0xFFEEEEEE),
            child: Text(text, style: const TextStyle(color: Color(0xFF252525), fontSize: 13)),
          ),
        ),
        Expanded(child: Chart(_option)),
      ],
    ),
  );

  ChartOption _build() {
    final data = ConstDataProvider<Map<String, Object?>>([
      {"month": "Jan", "city": "Tokyo", "temperature": 7},
      {"month": "Jan", "city": "London", "temperature": 3.9},
      {"month": "Feb", "city": "Tokyo", "temperature": 6.9},
      {"month": "Feb", "city": "London", "temperature": 4.2},
      {"month": "Mar", "city": "Tokyo", "temperature": 9.5},
      {"month": "Mar", "city": "London", "temperature": 5.7},
      {"month": "Apr", "city": "Tokyo", "temperature": 14.5},
      {"month": "Apr", "city": "London", "temperature": 8.5},
      {"month": "May", "city": "Tokyo", "temperature": 18.4},
      {"month": "May", "city": "London", "temperature": 11.9},
      {"month": "Jun", "city": "Tokyo", "temperature": 21.5},
      {"month": "Jun", "city": "London", "temperature": 15.2},
      {"month": "Jul", "city": "Tokyo", "temperature": 25.2},
      {"month": "Jul", "city": "London", "temperature": 17},
      {"month": "Aug", "city": "Tokyo", "temperature": 26.5},
      {"month": "Aug", "city": "London", "temperature": 16.6},
      {"month": "Sep", "city": "Tokyo", "temperature": 23.3},
      {"month": "Sep", "city": "London", "temperature": 14.2},
      {"month": "Oct", "city": "Tokyo", "temperature": 18.3},
      {"month": "Oct", "city": "London", "temperature": 10.3},
      {"month": "Nov", "city": "Tokyo", "temperature": 13.9},
      {"month": "Nov", "city": "London", "temperature": 6.6},
      {"month": "Dec", "city": "Tokyo", "temperature": 9.6},
      {"month": "Dec", "city": "London", "temperature": 4.8},
    ]);
    final encoders = <Encoder<Map<String, Object?>>>[
      xField('month'),
      yField('temperature', scale: const ScaleSpec(domains: [0, 30], nice: false, splitCount: 6)),
      styleField('city', scale: const ScaleSpec(ranges: [Color(0xFF2788FC), Color(0xFF22C5C7)])),
    ];
    final marks = [
      LineMark<Map<String, Object?>>(
        dataProvider: data,
        animation: AnimationSpec.none,
        encoders: encoders,
        lineStyle: const MonotoneXCurve(smooth: 0.55),
      ),
      PointMark<Map<String, Object?>>(
        dataProvider: data,
        animation: AnimationSpec.none,
        encoders: [
          ...encoders,
          Encoder.valueOf(dim: Dim.width, value: 5),
          Encoder.valueOf(dim: Dim.height, value: 5),
        ],
      ),
    ];
    return ChartOption(
      padding: const EdgeInsets.fromLTRB(16, 10, 24, 14),

      coord: [
        Cartesian(
          axisStyles: [
            const AxisSpec.ofX(title: AxisTitle('month', align: Align.center)),
            AxisSpec.ofY(
              title: const AxisTitle.ofY('temperature'),
              label: AxisLabel(formatter: (value) => "${{(value as num).round()}}°C"),
              splitLine: const SplitLine(dash: [3, 4]),
            ),
          ],
        ),
      ],
      marks: marks,
      toolTip: Tooltip(
        minWidth: 130,
        transitionDuration: Duration.zero,

        item: TooltipItemSpec.mapper((context, view, element, tooltip) {
          final leaf = element as LeafElement;
          final row = leaf.datum.origin as Map<String, Object?>;
          final value = row['temperature'];
          return TooltipItem(
            element: leaf,
            markIndex: leaf.datum.markIndex,
            title: row['city'] as String,
            value: value,
            desc: value.toString(),
            style: leaf.style,
            shape: ShapeSpec.circle,
            titleStyle: tooltip.getTitleStyle(context),
            descStyle: tooltip.getItemDescStyle(context),
          );
        }),
      ),
      interactions: [_InitialTooltip(marks.last, _readout)],
    );
  }
}

class _InitialTooltip extends TooltipInteraction {
  _InitialTooltip(this.mark, this.readout)
    : super(
        shared: true,
        crosshairsX: true,
        disableAutoHide: false,
        filter: (item) => identical(item.mark, mark),
      );
  final Mark mark;
  final ValueNotifier<String> readout;
  @override
  void onInit(Context context) {
    super.onInit(context);
    var shown = false;
    addDispose(
      context.listenerEvent<TooltipEvent>((event) {
        if (event.items.isEmpty) return;
        final rows = event.items.map((item) => item.element.datum.origin).toList();
        readout.value =
            'X: ${event.position.dx.toStringAsFixed(2)}, Y: ${event.position.dy.toStringAsFixed(2)}\n\nEventData: ${jsonEncode(rows)}';
      }),
    );
    addDispose(
      context.listenerEvent<LifecycleEvent>((event) {
        if (shown || event.type != LifecycleType.afterRender) return;
        final view = context.viewManager.markViewMap[mark];
        if (view == null) return;
        final item = view
            .getAllElements()
            .whereType<LeafElement>()
            .where((element) => element.datum.rowDimData(Dim.x) == 'Jul')
            .firstOrNull;
        if (item == null) return;
        shown = true;
        final position = view.localToGlobal(item.boundary.boxCenter, includeScroll: true);
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (!identical(contextOrNull, context) || context.isDisposed) return;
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
