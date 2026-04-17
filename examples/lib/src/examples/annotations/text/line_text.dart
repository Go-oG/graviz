import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final lineTextExample = _lineText();

ExampleItem _lineText() {
  final data = AssetDataProvider(
    asset: 'assets/data/alipay/blockchain.json',
    transform: [
      FoldTransform({'blockchain', 'nlp'}, key: 'type', value: 'value', retains: ['date']),
    ],
  );
  final annotation = ConstDataProvider([
    {
      'x': [DateTime.utc(2017, 9), DateTime.utc(2017, 12, 17)],
      'y': [72, 100],
      'label': '2017-12-17，受比特币影响\nblockchain 搜索热度达到峰值：100',
    },
  ]);

  return ExampleItem(
    '文本标记折线图',
    'assets/previews/annotations/text/line_text.png',
    sourceCode: exampleSources['annotations/text/line_text.dart']!,
    option: ChartOption(
      marks: [
        LineMark<Map<String, Object?>>(
          encoders: [
            Encoder.of(dim: Dim.x, accessor: (e, _) => DateTime.parse(e['date'] as String)),
            Encoder.of(dim: Dim.y, accessor: (e, _) => e['value']),
            Encoder.of(dim: Dim.style, accessor: (e, _) => e['type']),
          ],
          dataProvider: data,
        ),
        ConnectorMark<Map<String, Object?>>(
          encoders: [
            Encoder.of(dim: Dim.x, accessor: (e, _) => e['x']),
            Encoder.of(dim: Dim.y, accessor: (e, _) => e['y']),
            Encoder.valueOf(
              dim: Dim.style,
              value: const PaintStyle.stroke(strokeColor: Color(0xa62c3542)),
            ),
          ],
          dataProvider: annotation,
          connectLength1: 12,
        ),
        TextMark<Map<String, Object?>>(
          encoders: [
            Encoder.of(dim: Dim.x, accessor: (e, _) => (e['x'] as List).first),
            Encoder.of(dim: Dim.y, accessor: (e, _) => (e['y'] as List).first),
            Encoder.of(dim: Dim.label, accessor: (e, _) => e['label']),
          ],
          dataProvider: annotation,
          align: (_, _) => Alignment.bottomRight,
          offset: (_, _) => const Offset(-8, -8),
          maxWidth: 164,
          style: (_, _) => const LabelStyle(
            textAlign: TextAlign.left,
            maxLines: 3,
            textStyle: TextStyle(color: Color(0xa62c3542), fontSize: 10),
            decoration: BoxDecoration(
              color: Color(0x142c3542),
              borderRadius: BorderRadius.all(Radius.circular(2)),
            ),
          ),
        ),
      ],
    ),
  );
}
