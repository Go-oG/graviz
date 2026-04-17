import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final exponentialExample = ExampleItem(
  "指数回归线",
  'assets/previews/analysis/regression/exponential.png',
  sourceCode: exampleSources['analysis/regression/exponential.dart']!,
  option: _exponential(),
);

ChartOption _exponential() {
  const url = 'assets/data/antv/exponential-regression.json';
  return shared.regressionOption(
    points: AssetDataProvider(asset: url),
    line: AssetDataProvider(
      asset: url,
      transform: [
        shared.arrayPointMap,
        _exponentialRegression(extent: [0, 18]),
      ],
    ),
    x: (row) => shared.arrayX(row),
    y: (row) => shared.arrayY(row),
    xScale: const ScaleSpec(domains: [0, 18]),
    yScale: const ScaleSpec(domains: [0, 100000]),
    smooth: true,
  );
}

RegressionTransform _exponentialRegression({List<double>? extent}) {
  return RegressionTransform(
    method: RegressionMethods.exponential,
    fields: const ['x', 'y'],
    extent: extent,
  );
}
