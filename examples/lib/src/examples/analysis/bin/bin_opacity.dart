import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final binOpacityExample = ExampleItem(
  "透明度分箱",
  'assets/previews/analysis/bin/bin_opacity.png',
  sourceCode: exampleSources['analysis/bin/bin_opacity.dart']!,
  option: _binOpacity(),
);

ChartOption _binOpacity() {
  return ChartOption(
    padding: binPadding,
    theme: binTheme,
    legend: binLegend,
    coord: [binAxes(xTitle: 'weight', yTitle: 'height')],
    marks: [
      RectMark<Map<String, Object?>>(
        encoders: [
          xField('weight', scale: weightScale),
          yField('height', scale: const ScaleSpec(domains: [1.2, 2.22], interval: 0.2, nice: false, start0: false)),
          styleField('sex', scale: sexColors),
          seriesField('sex'),
          countEncoder(
            Dim.opacity,
            scale: const ScaleSpec(domains: [0, 80], ranges: [0, 0.86]),
          ),
        ],
        dataProvider: AssetDataProvider(asset: athletesAsset),
        shapeBuilder: binCell,
        transforms: [
          BinTransform(thresholdsX: 70, thresholdsY: 50, reducers: {Dim.opacity: Reducers.count}),
        ],
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
  );
}
