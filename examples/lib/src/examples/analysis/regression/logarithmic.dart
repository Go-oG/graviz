import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final logarithmicExample = ExampleItem(
  "对数回归线",
  'assets/previews/analysis/regression/logarithmic.png',
  sourceCode: exampleSources['analysis/regression/logarithmic.dart']!,
  option: _logarithmic(),
);

ChartOption _logarithmic() {
  const url = 'assets/data/antv/logarithmic-regression.json';
  return shared.regressionOption(
    points: AssetDataProvider(asset: url),
    line: AssetDataProvider(
      asset: url,
      transform: [
        _logarithmicRegression(extent: [0, 35]),
      ],
    ),
    x: (row) => row['x'],
    y: (row) => row['y'],
    xScale: const ScaleSpec(domains: [0, 35]),
    smooth: true,
  );
}

RegressionTransform _logarithmicRegression({List<double>? extent}) {
  return RegressionTransform(
    method: RegressionMethods.logarithmic,
    fields: const ['x', 'y'],
    extent: extent,
    stepCount: 500,
  );
}
