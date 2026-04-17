import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final lineBadgeExample = _lineBadge();

ExampleItem _lineBadge() {
  final data = AssetDataProvider(
    asset: 'assets/data/alipay/blockchain.json',
    transform: [
      FoldTransform({'blockchain', 'nlp'}, key: 'type', value: 'value', retains: ['date']),
    ],
  );

  return ExampleItem(
    '徽章标记的折线图',
    'assets/previews/annotations/shape/line_badge.png',
    sourceCode: exampleSources['annotations/shape/line_badge.dart']!,
    option: ChartOption(
      padding: const EdgeInsets.only(top: 40),
      marks: [
        LineMark<Map<String, Object?>>(
          encoders: [
            Encoder.of(dim: Dim.x, accessor: (e, _) => DateTime.parse(e['date'] as String)),
            Encoder.of(dim: Dim.y, accessor: (e, _) => e['value']),
            Encoder.of(dim: Dim.style, accessor: (e, _) => e['type']),
          ],
          dataProvider: data,
        ),
        PointMark<Map<String, Object?>>(
          encoders: [
            Encoder.of(dim: Dim.x, accessor: (e, _) => e['date']),
            Encoder.of(dim: Dim.y, accessor: (e, _) => e['value']),
            Encoder.valueOf(dim: Dim.width, value: 28),
            Encoder.valueOf(dim: Dim.height, value: 28),
            Encoder.valueOf(
              dim: Dim.style,
              value: const PaintStyle.fill(fillColor: Color(0x8c6395fa)),
            ),
          ],
          dataProvider: ConstDataProvider([
            {'date': DateTime.utc(2017, 12, 17), 'value': 100},
          ]),
        ),
        TextMark<Map<String, Object?>>(
          encoders: [
            Encoder.of(dim: Dim.x, accessor: (e, _) => e['date']),
            Encoder.of(dim: Dim.y, accessor: (e, _) => e['value']),
            Encoder.of(dim: Dim.label, accessor: (e, _) => e['label']),
          ],
          dataProvider: ConstDataProvider([
            {'date': DateTime.utc(2017, 12, 17), 'value': 100, 'label': '100'},
          ]),
          align: (_, _) => Alignment.center,
          style: (_, _) => const LabelStyle(
            textStyle: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    ),
  );
}
