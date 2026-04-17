import 'dart:ui';

import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final pieHoverScaleExample = ExampleItem(
  '增加交互的饼图',
  'assets/previews/charts/pie/pie_hover_scale.gif',
  sourceCode: exampleSources['charts/pie/pie_hover_scale.dart']!,
  option: ChartOption(
    marks: [basicPieMark(colors: _hoverStyles, stateResolver: (_) => null, tileCache: false)],
    coord: [
      Theta(outerRadius: const Num.percent(0.89), padding: piePlotPadding, axisStyles: pieAxes),
    ],
    legend: pieLegend(bottom: 40),
    toolTip: piePercentageTooltip,
    interactions: [_PieHoverScale(), TooltipInteraction(shared: false)],
  ),
);

const _sliceBorder = Color(0xffffffff);
final _hoverStyles = [
  for (final color in const [
    Color(0xff2888fe),
    Color(0xff2acbca),
    Color(0xffef8e55),
    Color(0xffd687fe),
    Color(0xff7e6cfc),
  ])
    PaintStyle(fillColor: color, strokeColor: _sliceBorder, strokeWidth: 1.5),
];

/// 沿用框架的悬停命中和状态切换，以饼图圆心为缩放原点。
class _PieHoverScale extends ElementHoverScale {
  _PieHoverScale() : super(hoverScaleRatio: 1.16);

  @override
  void repaintDirty(MarkView view, List<Rect> dirty) {
    if (view.parent == null) return;
    for (final element in view.getAllElements().whereType<MarkElement>()) {
      final sector = element.boundary;
      if (sector is! PolarBoundary) continue;
      final active = element.containsState(NodeState.active);
      final scale = active ? hoverScaleRatio : 1.0;
      if (element.shape.scaleX == scale) continue;
      dirty.add(element.paintBounds);
      element.shape
        ..transformOrigin = sector.center
        ..scale = scale;
      element.style = element.style.copyWith(
        strokeColor: active ? const Color(0xff252525) : _sliceBorder,
      );
      dirty.add(element.paintBounds);
    }
    super.repaintDirty(view, dirty);
  }
}
