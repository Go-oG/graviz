import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final pointLabelExample = ExampleItem(
  "标签散点图",
  'assets/previews/charts/point/point_label.png',
  sourceCode: exampleSources['charts/point/point_label.dart']!,
  option: _buildLabeledScatter(),
);

/// 标签散点图
ChartOption _buildLabeledScatter() {
  return ChartOption(
    marks: [
      PointMark<Map<String, Object?>>(
        label: DataLabel(
          text: (MarkElement e) {
            if (e is! LeafElement) {
              return null;
            }
            final s = e.datum.rowData.get(Dim.of('label')).toString();
            return LabelData([LabelItem(s)]);
          },
          offset: (e) => const Offset(10, 0),
          position: (e) => LabelPosition.centerRight,
          style: (e) => const LabelStyle(textStyle: TextStyle(fontSize: 10, color: Colors.black)),
        ),
        encoders: [
          xField('mpg'),
          yField('hp'),
          Encoder.valueOf(dim: Dim.shape, value: ShapeSpec.circle),
          Encoder.of(dim: Dim.of('label'), accessor: (e, _) => [e['name']]),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/474e51c8-b47b-4bb6-b3ed-87813a960df2.csv',
        ),
      ),
    ],
  );
}
