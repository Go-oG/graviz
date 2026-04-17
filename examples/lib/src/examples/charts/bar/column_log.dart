import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final columnLogExample = ExampleItem(
  "对数柱形图",
  'assets/previews/charts/bar/column_log.png',
  sourceCode: exampleSources['charts/bar/column_log.dart']!,
  option: ChartOption(
    marks: [
      IntervalMark<Map<String, Object?>>(
        encoders: [
          Encoder.of(dim: Dim.x, fieldName: 'letter', accessor: (e, _) => (e)['letter']),
          Encoder.of(
            dim: Dim.y,
            fieldName: '',
            accessor: (e, _) => [(e)['frequency'], kAccuracy],
            scale: const ScaleSpec(type: ScaleType.log),
          ),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/fb9db6b7-23a5-4c23-bbef-c54a55fee580.csv',
        ),
      ),
    ],
  ),
);
