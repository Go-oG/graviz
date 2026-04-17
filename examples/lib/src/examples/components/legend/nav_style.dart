import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart' hide Align, Tooltip, Animation;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final navStyleExample = ExampleItem(
  '分页器样式',
  'assets/previews/components/legend/nav_style.png',
  sourceCode: exampleSources['components/legend/nav_style.dart']!,
  option: ChartOption(
    padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
    animation: AnimationSpec.none,
    legend: const Legend(
      layout: LegendLayout.paged,
      pageSize: 1,
      maxWidth: 300,
      icon: ShapeSpec.rect,
      pager: _ChinesePager(),
    ),
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(title: AxisTitle('genre', align: Align.center)),
          AxisSpec.ofY(
            title: AxisTitle.ofY('sold'),
            splitLine: SplitLine(dash: [2, 3]),
          ),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        dataProvider: ConstDataProvider(const [
          {'genre': 'Sports', 'sold': 50},
          {'genre': 'Strategy', 'sold': 115},
          {'genre': 'Action', 'sold': 120},
          {'genre': 'Shooter', 'sold': 350},
          {'genre': 'Other', 'sold': 150},
        ]),
        encoders: [
          xField('genre'),
          yField('sold', scale: const ScaleSpec(domains: [0, 350], interval: 50, nice: false)),
          styleField(
            'genre',
            scale: const ScaleSpec(
              ranges: [
                Color(0xff2688f8),
                Color(0xff25c5c8),
                Color(0xfff39159),
                Color(0xffd687fe),
                Color(0xff7e6cfc),
              ],
            ),
          ),
        ],
      ),
    ],
    interactions: [LegendFilter(enableHover: false), _StartOnThirdPage()],
  ),
);

class _ChinesePager implements LegendPager {
  const _ChinesePager();

  @override
  Widget build(BuildContext context, LegendPagerContext details) {
    const blue = Color(0xff2989ff);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _button(() => _move(details, backwards: true), '▲', '上一页'),
        Text(
          '第${details.pageIndex + 1}页/共${details.pageCount}页',
          style: const TextStyle(
            color: blue,
            fontSize: 15,
            fontFamily: 'NotoSansSC',
            shadows: [Shadow(color: Color(0xffd3d3d3), blurRadius: 7, offset: Offset(2, 2))],
          ),
        ),
        _button(() => _move(details, backwards: false), '▼', '下一页'),
      ],
    );
  }

  void _move(LegendPagerContext details, {required bool backwards}) {
    if (backwards && details.canPrevious) {
      details.previous();
      return;
    }
    if (!backwards && details.canNext) {
      details.next();
      return;
    }
    final chart = chartScope.getContext(details.option);
    if (chart == null) return;
    chart.dispatchAction(
      chart,
      LegendAction(
        result: chart.legendManager.legends.toList(),
        pageIndex: backwards ? details.pageCount - 1 : 0,
      ),
    );
  }

  Widget _button(VoidCallback? onPressed, String arrow, String label) => SizedBox(
    height: 14,
    width: 36,
    child: IconButton(
      onPressed: onPressed,
      icon: Text(arrow),
      tooltip: label,
      iconSize: 16,
      color: const Color(0xff2989ff),
      padding: EdgeInsets.zero,
    ),
  );
}

class _StartOnThirdPage extends Interaction {
  _StartOnThirdPage() : super(events: const []);

  @override
  void onInit(Context context) {
    super.onInit(context);
    var initialized = false;
    addDispose(
      context.listenerEvent<LifecycleEvent>((event) {
        if (initialized || event.type != LifecycleType.afterRender) return;
        final items = context.legendManager.legends;
        if (items.isEmpty) return;
        initialized = true;
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (!identical(contextOrNull, context) || context.isDisposed) return;
          dispatchAction(LegendAction(result: items.toList(), pageIndex: 2));
        });
      }),
    );
  }
}
