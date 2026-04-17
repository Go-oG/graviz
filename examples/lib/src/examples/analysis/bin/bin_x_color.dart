import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final binXColorExample = ExampleItem(
  "颜色分类直方图",
  'assets/previews/analysis/bin/bin_x_color.png',
  sourceCode: exampleSources['analysis/bin/bin_x_color.dart']!,
  option: _binXColor(),
);

ChartOption _binXColor() {
  return ChartOption(
    padding: binPadding,
    theme: binTheme,
    legend: binLegend,
    coord: [binAxes(xTitle: 'weight', yTitle: 'count', yTitleGap: 14)],
    marks: [
      IntervalMark<Map<String, Object?>>(
        encoders: [
          xField('weight', scale: weightScale),
          styleField('sex', scale: sexColors),
          seriesField('sex'),
          countEncoder(Dim.y, scale: const ScaleSpec(interval: 100, nice: false)),
        ],
        dataProvider: AssetDataProvider(asset: athletesAsset),
        shapeBuilder: (view, spec, desc) => binColumn(view, spec, desc, verticalGap: 0.7),
        transforms: [
          BinXTransform(thresholds: 70, reducers: {Dim.y: Reducers.count}),
          StackMarkTransform(sorter: FieldDataRowSorter([Dim.series])),
        ],
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
  );
}
