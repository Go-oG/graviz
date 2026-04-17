import 'dart:math' as math;

import 'package:graviz/graviz.dart';
import 'package:flutter/painting.dart';

import '../../../data/asset_data_provider.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final fisheyeExample = ExampleItem(
  '鱼眼',
  'assets/previews/interaction/other/fisheye.gif',
  sourceCode: exampleSources['interaction/other/fisheye.dart']!,
  option: ChartOption(
    padding: const EdgeInsets.fromLTRB(38, 20, 70, 20),
    legend: const Legend(
      maxWidth: null,
      margin: EdgeInsets.only(bottom: 12),
      icon: ShapeSpec.circle,
    ),
    theme: ChartTheme.light.copyWith(legendTextStyle: _axisTitle),
    coord: [
      Cartesian(
        axisStyles: [
          const AxisSpec.ofX(
            label: AxisLabel(style: _axisText, padding: 4),
            title: AxisTitle('GDP', align: Align.center, labelStyle: _axisTitle),
          ),
          AxisSpec.ofY(
            title: const AxisTitle.ofY('LifeExpectancy', labelStyle: _axisTitle),
            label: AxisLabel(style: _axisText, padding: 4),
            splitLine: const SplitLine(dash: [3, 4]),
          ),
        ],
      ),
    ],
    marks: [
      PointMark<Map<String, Object?>>(
        dataProvider: AssetDataProvider(asset: 'assets/data/alipay/bubble.json'),
        animation: AnimationSpec.none,
        clip: false,
        tileCache: false,
        layoutTransform: const _BubbleLayout(),
        encoders: [
          xField('GDP', scale: const ScaleSpec(start0: false, nice: false)),
          yField(
            'LifeExpectancy',
            scale: const ScaleSpec(start0: false, nice: false, splitCount: 8),
          ),
          styleField(
            'continent',
            scale: ScaleSpec(
              ranges: [
                for (final color in _colors)
                  PaintStyle(
                    fillColor: color.withValues(alpha: 0.3),
                    strokeColor: color.withValues(alpha: 0.75),
                    strokeWidth: 1,
                  ),
              ],
            ),
          ),
          for (final dim in const [Dim.width, Dim.height])
            Encoder.of(
              dim: dim,
              accessor: (row, _) => row['Population'],
              scale: const ScaleSpec(type: ScaleType.power, base: 0.5, ranges: [12, 40]),
            ),
        ],
      ),
    ],
    interactions: [_BubbleFisheye()],
  ),
);

const _axisText = LabelStyle(
  textStyle: TextStyle(fontSize: 12, color: Color(0xFF969696), fontFamily: 'NotoSansSC'),
);
const _axisTitle = LabelStyle(
  textStyle: TextStyle(fontSize: 12, color: Color(0xFF282828), fontFamily: 'NotoSansSC'),
);

const _colors = [Color(0xFF368AFF), Color(0xFF44CCCD), Color(0xFFF39159), Color(0xFFD687FE)];

class _BubbleFisheye extends FisheyeInteraction {
  _BubbleFisheye()
    : super(
        xFisheye: FisheyeScale(radius: 0.8, distortion: 0.65),
        yFisheye: FisheyeScale(radius: 0.8, distortion: 0.65),
      );

  late final _layout = FrameCoalescer<Context>(
    callback: (c) {
      if (!c.isDisposed) c.viewManager.coordView?.requestLayout(LayoutReason.forceLayout);
    },
  );

  @override
  void onHoverStart(Context c, GestureEvent event) {
    super.onHoverStart(c, event);
    _layout.call(c);
  }

  @override
  void onHoverUpdate(Context c, GestureEvent event) {
    super.onHoverUpdate(c, event);
    _layout.call(c);
  }

  @override
  void onHoverEnd(Context c, GestureEvent event) {
    super.onHoverEnd(c, event);
    _layout.call(c);
  }

  @override
  void onDetach(Context context) {
    _layout.cancel();
    super.onDetach(context);
  }
}

class _BubbleLayout extends PointLayout {
  const _BubbleLayout();

  @override
  void layout(CoreMarkView view, List<MarkElement> elements) {
    super.layout(view, elements);
    final lens = view.coord.coord.transform.whereType<FisheyeTransform>().firstOrNull;
    if (lens == null) return;
    final xScale = view.scaleOf(view.mark, Dim.x);
    final yScale = view.scaleOf(view.mark, Dim.y);
    for (final point in elements.whereType<LeafElement>()) {
      final attr = point.attr;
      final x = PositionPicker.pick(point.datum, xScale, isX: true);
      final y = PositionPicker.pick(point.datum, yScale, isX: false);
      if (attr is! Rect2LayoutAttr || x == null || y == null) continue;
      final dx = x.value - lens.fisheyeX.focus;
      final dy = y.value - lens.fisheyeY.focus;
      final size = 0.6 + 1.7 * math.exp(-7 * (dx * dx + dy * dy));
      attr.width *= size;
      attr.height *= size;
    }
  }
}
