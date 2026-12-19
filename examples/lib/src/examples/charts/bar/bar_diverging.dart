import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final barDivergingExample = ExampleItem(
  "发散条形图",
  'assets/previews/charts/bar/bar_diverging.png',
  sourceCode: exampleSources['charts/bar/bar_diverging.dart']!,
  option: ChartOption(
    marks: [
      IntervalMark<Map<String, Object?>>(
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/87b2ff47-2a33-4509-869c-dae4cdd81163.csv',
          transform: [FilterTransform((e) => 2000.equal(e['year'] as num))],
        ),
        encoders: [
          yOf((e) => e['age'].toString(), scale: ScaleSpec(innerPadding: 0.15, sortDomain: true, reverseDomain: true)),

          xOf((e) {
              final sex = (e)['sex'] == 1;
              final v = e['people'] as num;
              if (sex) {
                return [-v, 0];
              }
              return [0, v];
            }),
          styleOf((e) => e['sex'].toString()),
        ],
      ),
    ],
  ),
);
