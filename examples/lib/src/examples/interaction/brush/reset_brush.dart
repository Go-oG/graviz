import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart' hide Align, Tooltip;
import 'package:graviz/graviz.dart';

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

final resetBrushExample = ExampleItem.of(
  '重置刷选',
  'assets/previews/interaction/brush/reset_brush.gif',
  sourceCode: exampleSources['interaction/brush/reset_brush.dart']!,
  builder: (_) => const _Example(),
);

const _brush = Brush(
  supportMulti: false,
  mode: BrushMode.xy,
  strategy: BrushHitStrategy.center,
  selectedHandles: {},
  style: PaintStyle.fill(fillColor: Color(0x3C555555)),
);
const _styles = [
  PaintStyle.stroke(strokeColor: Color(0xFF368AFF), strokeWidth: 1),
  PaintStyle.stroke(strokeColor: Color(0xFF44CCCD), strokeWidth: 1),
];

class _Example extends StatefulWidget {
  const _Example();
  @override
  State<_Example> createState() => _ExampleState();
}

class _ExampleState extends State<_Example> {
  final _zoom = BrushZoomInteraction(brush: _brush);
  late final _option = _build();

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addPostFrameCallback(_showInitialSelection);
  }

  void _showInitialSelection(Duration _) {
    if (!mounted) return;
    final chart = chartScope.getContext(_option);
    if (chart == null) return;
    final view = chart.viewManager.coordView;
    if (view == null || !view.hasSize) {
      // 散点数据异步加载，等绘图区可用后只应用一次初始选区。
      late final EventSubscription subscription;
      subscription = chart.listenerEvent<LifecycleEvent>((event) {
        if (event.type != LifecycleType.afterRender) return;
        if (chart.viewManager.coordView?.hasSize != true) return;
        subscription.dispose();
        SchedulerBinding.instance.addPostFrameCallback(_showInitialSelection);
      });
      return;
    }

    NormalizedRange? range(Dim dim, num lower, num upper) {
      final scale = chart.scaleOf(_option.marks.single, dim);
      if (scale == null) return null;
      final start = ScaleAdapter.mapPosition(scale, lower);
      final end = ScaleAdapter.mapPosition(scale, upper);
      return start == null || end == null ? null : NormalizedRange.of(start, end);
    }

    final x = range(Dim.x, 68, 78);
    final y = range(Dim.y, 175.45, 178.35);
    if (x == null || y == null) return;
    final selection = DomainRangeSelection(domainX: x, domainY: y);
    final rect = const BrushSelectionMapper().pixelsOf(chart, view, selection);
    _zoom.moveToSelection(chart, view.coord, rect, notifyEvent: false);
  }

  ChartOption _build() {
    final mark = PointMark<Map<String, Object?>>(
      animation: AnimationSpec.none,
      dataProvider: AssetDataProvider(asset: 'assets/data/alipay/scatter.json'),
      encoders: [
        xField('weight', scale: const ScaleSpec(start0: false, nice: false)),
        yField('height', scale: const ScaleSpec(start0: false, nice: false, splitCount: 7)),
        styleField('gender', scale: const ScaleSpec(ranges: _styles)),
        ...sizeValue(6),
      ],
    );
    return ChartOption(
      padding: const EdgeInsets.fromLTRB(16, 14, 26, 16),
      legend: const Legend(icon: ShapeSpec.circle, margin: EdgeInsets.only(bottom: 12)),
      marks: [mark],
      coord: [
        Cartesian(
          axisStyles: const [
            AxisSpec.ofX(
              title: AxisTitle('weight', align: Align.center),
              splitLine: SplitLine(dash: [2, 5]),
            ),
            AxisSpec.ofY(
              title: AxisTitle.ofY('height'),
              splitLine: SplitLine(dash: [2, 5]),
            ),
          ],
        ),
      ],
      interactions: [_zoom],
    );
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0xFFFFFFFF),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 12, top: 4),
          child: OutlinedButton(
            onPressed: _zoom.reset,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(52, 25),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(2)),
              ),
              foregroundColor: const Color(0xFF252525),
              backgroundColor: const Color(0xFFF2F2F2),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              textStyle: const TextStyle(fontSize: 12, fontFamily: 'NotoSansSC'),
            ),
            child: const Text('reset'),
          ),
        ),
        Expanded(child: Chart(_option)),
      ],
    ),
  );
}
