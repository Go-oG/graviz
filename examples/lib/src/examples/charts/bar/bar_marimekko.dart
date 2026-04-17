import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final barMarimekkoExample = ExampleItem(
  "马赛克图",
  'assets/previews/charts/bar/bar_marimekko.png',
  sourceCode: exampleSources['charts/bar/bar_marimekko.dart']!,
  option: ChartOption(
    marks: [
      IntervalMark<Map<String, Object?>>(
        encoders: [
          Encoder.of(
            dim: Dim.x,
            fieldName: 'market',
            accessor: (e, _) => (e)['market'],
            scale: ScaleSpec(innerPadding: 0.01, outerPadding: 0),
          ),
          Encoder.of(dim: Dim.y, fieldName: 'value', accessor: (e, _) => (e)['value']),
          Encoder.of(dim: Dim.style, fieldName: 'segment', accessor: (e, _) => (e)['segment']),
        ],
        //  label: DataLabel(formater:LabelFormatter() Dim.y, position: LabelPosition.topLeft, offset: Offset(8, 8)),
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/3041da62-1bf4-4849-aac3-01a387544bf4.csv',
        ),
        transforms: [
          FlexTransform(reducer: Reducers.sum),
          StackMarkTransform(),
          NormalizeMarkTransform(),
        ],
      ),
    ],
    coord: [
      Cartesian(axisStyles: [AxisSpec.ofX(enable: false)]),
    ],
  ),
);
