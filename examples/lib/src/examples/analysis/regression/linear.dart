import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final linearExample = ExampleItem(
  "线性回归线",
  'assets/previews/analysis/regression/linear.png',
  sourceCode: exampleSources['analysis/regression/linear.dart']!,
  option: _linear(),
);

ChartOption _linear() {
  const url = 'assets/data/antv/linear-regression.json';
  return shared.regressionOption(
    points: AssetDataProvider(asset: url),
    line: AssetDataProvider(
      asset: url,
      transform: [
        shared.arrayPointMap,
        _linearRegression(extent: [0, 1]),
      ],
    ),
    x: (row) => shared.arrayX(row),
    y: (row) => shared.arrayY(row),
    xScale: const ScaleSpec(domains: [0, 1]),
    yScale: const ScaleSpec(domains: [0, 5]),
  );
}

RegressionTransform _linearRegression({List<double>? extent}) {
  return RegressionTransform(
    method: RegressionMethods.linear,
    fields: const ['x', 'y'],
    extent: extent,
    stepCount: 500,
  );
}
