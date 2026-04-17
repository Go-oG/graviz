import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final boxplotOutlierExample = ExampleItem(
  '带异常点箱线图',
  'assets/previews/charts/box/boxplot_outlier.png',
  sourceCode: exampleSources['charts/box/boxplot_outlier.dart']!,
  option: _boxplotOutlier(),
);

ChartOption _boxplotOutlier() {
  final source = AssetDataProvider(asset: shared.morleyUrl);
  return ChartOption(
    marks: [
      shared.boxMark(
        shared.boxplotDataProvider(source: source, xField: 'Expt', yField: 'Speed'),
        xField: 'Expt',
        yField: 'value',
        categoryScale: shared.experimentScale,
        valueScale: shared.speedWithOutliers,
      ),
      shared.outlierMark(
        shared.outlierDataProvider(source: source, xField: 'Expt', yField: 'Speed'),
        xField: 'Expt',
        categoryScale: shared.experimentScale,
        valueScale: shared.speedWithOutliers,
      ),
    ],
    coord: [shared.boxAxes(categoryTitle: 'Expt', valueTitle: 'Speed')],
    padding: shared.boxPadding,
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
    toolTip: Tooltip(confine: true),
  );
}
