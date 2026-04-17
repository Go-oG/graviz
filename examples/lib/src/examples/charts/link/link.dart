import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final linkExample = ExampleItem(
  "箭线",
  'assets/previews/charts/link/link.png',
  sourceCode: exampleSources['charts/link/link.dart']!,
  option: _build(),
);

ChartOption _build() {
  return ChartOption(
    marks: [
      LinkMark<Map<String, Object?>>(
        arrow: true,
        arrowSize: Num.fixed(6),
        encoders: [
          Encoder.of(
            dim: Dim.x,
            accessor: (e, _) => [e['POP_1980'], e['POP_2015']],
            scale: ScaleSpec(type: ScaleType.log),
          ),
          Encoder.of(dim: Dim.y, accessor: (e, _) => [e['R90_10_1980'], e['R90_10_2015']]),
          Encoder.of(
            dim: Dim.style,
            accessor: (e, _) {
              return (e['R90_10_2015'] as num) - (e['R90_10_1980'] as num);
            },
          ),
        ],
        dataProvider: AssetDataProvider(asset: 'assets/data/alipay/metros.json'),
      ),
    ],
  );
}
