import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final boxplotExample = ExampleItem(
  '无异常点箱线图',
  'assets/previews/charts/box/boxplot.png',
  sourceCode: exampleSources['charts/box/boxplot.dart']!,
  option: _boxplot(),
);

ChartOption _boxplot() {
  return ChartOption(
    marks: [
      shared.boxMark(
        shared.boxplotDataProvider(url: shared.morleyUrl, xField: 'Expt', yField: 'Speed', trimWhiskers: false),
        xField: 'Expt',
        yField: 'value',
        categoryScale: shared.experimentScale,
        valueScale: const ScaleSpec(domains: [620, 1070], start0: false, nice: false, interval: 100),
      ),
    ],
    coord: [shared.boxAxes(categoryTitle: 'Expt', valueTitle: 'Speed')],
    padding: shared.boxPadding,
  );
}
