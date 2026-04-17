import 'package:flutter/widgets.dart' show Color, LayoutBuilder;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final donutBaseExample = ExampleItem(
  '简单环图',
  'assets/previews/charts/pie/donut_base.png',
  sourceCode: exampleSources['charts/pie/donut_base.dart']!,
  option: _wideOption,
  builder: (_) => LayoutBuilder(
    builder: (_, constraints) => Chart(constraints.maxWidth < 520 ? _compactOption : _wideOption),
  ),
);

final _wideOption = _buildDonut();
final _compactOption = _buildDonut(compact: true);
const _centerColor = Color(0xff8c8c8c);

ChartOption _buildDonut({bool compact = false}) {
  return ChartOption(
    marks: [
      basicPieMark(),
      pieCenterText('主机', dy: compact ? -30 : -46, size: compact ? 19 : 40, color: _centerColor),
      pieCenterText('200台', dy: compact ? 0 : 14, size: compact ? 24 : 50, color: _centerColor),
    ],
    coord: [
      Theta(
        outerRadius: const Num.percent(0.89),
        innerRadius: const Num.percent(0.55),
        padding: piePlotPadding,
        axisStyles: pieAxes,
      ),
      pieTextCoord(),
    ],
    legend: pieLegend(),
    toolTip: piePercentageTooltip,
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
  );
}
