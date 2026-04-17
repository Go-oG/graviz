import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final streamgraphExample = ExampleItem(
  "河流图",
  'assets/previews/charts/area/streamgraph.png',
  sourceCode: exampleSources['charts/area/streamgraph.dart']!,
  option: _buildStreamgraph(),
);

ChartOption _buildStreamgraph() {
  return ChartOption(
    padding: areaPadding,
    coord: [industryAxes()],
    legend: const Legend(maxWidth: double.infinity, icon: ShapeSpec.rect),
    marks: [
      AreaMark<Map<String, Object?>>(
        encoders: [
          industryDate(),
          yField('unemployed', scale: const ScaleSpec(nice: false, interval: 2000)),
          styleField<Map<String, Object?>>('industry'),
        ],
        dataProvider: AssetDataProvider(asset: 'assets/data/antv/unemployment-by-industry.json'),
        transforms: [
          StackMarkTransform(),
          SymmetryTransform(groupBy: [Dim.x]),
        ],
      ),
    ],
  );
}
