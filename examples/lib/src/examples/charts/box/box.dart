import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final boxExample = ExampleItem(
  '预处理箱线图',
  'assets/previews/charts/box/box.png',
  sourceCode: exampleSources['charts/box/box.dart']!,
  option: _box(),
);

ChartOption _box() {
  return ChartOption(
    marks: [shared.boxMark(ConstDataProvider(shared.regionBoxData), colors: shared.regionColors)],
    coord: [shared.boxAxes(categoryTitle: 'x', valueTitle: 'y')],
    padding: shared.boxPadding,
    legend: const Legend(show: false),
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
    toolTip: Tooltip(confine: true),
  );
}
