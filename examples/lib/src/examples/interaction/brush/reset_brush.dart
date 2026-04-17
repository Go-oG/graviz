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
  late final _option = _build();
  late final _brushInteraction = _BrushZoom();

  ChartOption _build() {
    final mark = PointMark<Map<String, Object?>>(
      animation: AnimationSpec.none,

      dataProvider: AssetDataProvider(asset: 'assets/data/alipay/scatter.json'),
      encoders: [
        xField('weight', scale: const ScaleSpec(start0: false, nice: false)),
        yField('height', scale: const ScaleSpec(start0: false, nice: false, splitCount: 7)),
        styleField('gender', scale: const ScaleSpec(ranges: _styles)),
        Encoder.valueOf(dim: Dim.width, value: 6),
        Encoder.valueOf(dim: Dim.height, value: 6),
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
      interactions: [_brushInteraction],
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
            onPressed: () {
              _brushInteraction.reset();
            },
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

class _BrushZoom extends AbstractBrushInteraction {
  _BrushZoom() : super(brush: _brush);

  @override
  void onInit(Context context) {
    super.onInit(context);
    var initialized = false;
    addDispose(
      context.listenerEvent<LifecycleEvent>((event) {
        if (initialized || event.type != LifecycleType.afterRender) return;
        final view = context.viewManager.coordView;
        if (view == null || context.marks.isEmpty) return;
        final mark = context.marks.first;
        final x = _range(context.scaleOf(mark, Dim.x), 68, 78);
        final y = _range(context.scaleOf(mark, Dim.y), 175.45, 178.35);
        if (x == null || y == null) return;
        initialized = true;
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (identical(contextOrNull, context) && !context.isDisposed) {
            // 笛卡尔 Y 轴的视口从顶部开始，数值比例尺从底部开始。
            _zoom(view, x, NormalizedRange.of(1 - y.maxValue.value, 1 - y.minValue.value));
          }
        });
      }),
    );
  }

  NormalizedRange? _range(Scale? scale, num lower, num upper) {
    if (scale == null) return null;
    final start = ScaleAdapter.mapPosition(scale, lower);
    final end = ScaleAdapter.mapPosition(scale, upper);
    return start == null || end == null ? null : NormalizedRange.of(start, end);
  }

  @override
  void didEndBrush(Context context, CoordView coord, Rect rect) {
    final range = const BrushSelectionMapper().selectionOf(context, coord, rect);
    removeBrush(c: context, notifyEvent: false);
    _zoom(coord, range.domainX, range.domainY);
  }

  void reset() {
    final view = context.viewManager.coordView;
    if (view != null) _zoom(view, NormalizedRange.full, NormalizedRange.full);
  }

  void _zoom(CoordView view, NormalizedRange x, NormalizedRange y) {
    for (final (dim, range) in [(AxisDim.x, x), (AxisDim.y, y)]) {
      dispatchAction(
        CoordZoomToRangeAction(
          coord: view.coord,
          direction: dim,
          range: range,
          expandMaxZoom: true,
        ),
      );
    }
  }
}
