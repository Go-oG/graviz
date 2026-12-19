import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final poissonExample = ExampleItem(
  "珀林噪声场",
  'assets/previews/charts/vector/poisson.png',
  sourceCode: exampleSources['charts/vector/poisson.dart']!,
  option: ChartOption(
    marks: [
      PointMark<Map<String, Object?>>(
        encoders: [
          xOf((datum) => datum["x"], fieldName: "x"),
          yOf((datum) => datum["y"], fieldName: "y"),
          styleOf((datum) => datum["black"], fieldName: "black"),
        ],
        dataProvider: AssetDataProvider(
          asset:
              'assets/data/alipay/poisson-disk.json',
        ),
        transforms: [],
      ),
    ],
    interactions: Interactions.basic(),
  ),
);
