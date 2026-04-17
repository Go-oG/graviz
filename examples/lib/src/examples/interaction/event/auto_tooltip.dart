import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart' hide Align;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final autoTooltipExample = ExampleItem.of(
  '自动提示',
  'assets/previews/interaction/event/auto_tooltip.webp',
  sourceCode: exampleSources['interaction/event/auto_tooltip.dart']!,
  builder: (_) => const _Example(),
);

class _Example extends StatefulWidget {
  const _Example();
  @override
  State<_Example> createState() => _ExampleState();
}

class _ExampleState extends State<_Example> {
  late final _option = _build();

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: const Color(0xFFFFFFFF), child: Chart(_option));

  ChartOption _build() {
    final data = ConstDataProvider<Map<String, Object?>>([
      for (final (i, genre) in const ['Sports', 'Strategy', 'Action', 'Shooter', 'Other'].indexed)
        {
          'genre': genre,
          'sold': const [48, 115, 120, 350, 150][i],
        },
    ]);
    final encoders = <Encoder<Map<String, Object?>>>[
      xField('genre'),
      yField('sold', scale: const ScaleSpec(domains: [0, 350], nice: false, splitCount: 7)),
      styleField(
        'genre',
        scale: const ScaleSpec(
          ranges: [
            Color(0xFF2888FE),
            Color(0xFF25C5C8),
            Color(0xFFF39159),
            Color(0xFFD687FE),
            Color(0xFF7E6CFC),
          ],
        ),
      ),
    ];
    final marks = [
      IntervalMark<Map<String, Object?>>(
        dataProvider: data,
        animation: AnimationSpec.none,
        encoders: encoders,
      ),
    ];
    return ChartOption(
      padding: const EdgeInsets.fromLTRB(16, 10, 24, 14),
      legend: const Legend(
        maxWidth: null,
        icon: ShapeSpec.rect,
        margin: EdgeInsets.only(bottom: 10),
      ),
      coord: [
        Cartesian(
          axisStyles: [
            const AxisSpec.ofX(title: AxisTitle('genre', align: Align.center)),
            AxisSpec.ofY(
              title: const AxisTitle.ofY('sold'),

              splitLine: const SplitLine(dash: [3, 4]),
            ),
          ],
        ),
      ],
      marks: marks,
      toolTip: Tooltip(
        minWidth: 130,
        transitionDuration: Duration.zero,
        fixPosition: const [Num.percent(.56), Num.percent(.28)],
        item: TooltipItemSpec.mapper((context, view, element, tooltip) {
          final leaf = element as LeafElement;
          final row = leaf.datum.origin as Map<String, Object?>;
          final value = row['sold'];
          return TooltipItem(
            element: leaf,
            markIndex: leaf.datum.markIndex,
            title: 'sold',
            value: value,
            desc: value.toString(),
            style: leaf.style,
            shape: ShapeSpec.circle,
            titleStyle: tooltip.getTitleStyle(context),
            descStyle: tooltip.getItemDescStyle(context),
          );
        }),
      ),
      interactions: [_InitialTooltip(marks.last)],
    );
  }
}

class _InitialTooltip extends TooltipInteraction {
  _InitialTooltip(this.mark)
    : super(
        shared: false,
        crosshairsX: false,
        disableAutoHide: true,
        filter: (item) => identical(item.mark, mark),
      );
  final Mark mark;

  @override
  void onInit(Context context) {
    super.onInit(context);
    var shown = false;

    addDispose(
      context.listenerEvent<LifecycleEvent>((event) {
        if (shown || event.type != LifecycleType.afterRender) return;
        final view = context.viewManager.markViewMap[mark];
        if (view == null) return;
        final item = view
            .getAllElements()
            .whereType<LeafElement>()
            .where((element) => element.datum.rowDimData(Dim.x) == 'Action')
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
