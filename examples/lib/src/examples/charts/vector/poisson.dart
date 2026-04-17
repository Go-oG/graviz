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
          Encoder.of(
            dim: Dim.x,
            fieldName: "x",
            accessor: (datum, _) => datum["x"],
          ),
          Encoder.of(
            dim: Dim.y,
            fieldName: "y",
            accessor: (datum, _) => datum["y"],
          ),
          Encoder.of(
            dim: Dim.style,
            fieldName: "black",
            accessor: (datum, _) => datum["black"],
          ),
        ],
        dataProvider: AssetDataProvider(
          asset:
              'assets/data/alipay/poisson-disk.json',
        ),
        transforms: [],
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
  ),
);
