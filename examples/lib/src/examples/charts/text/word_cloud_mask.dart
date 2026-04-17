import 'package:flutter/painting.dart';
import 'package:graviz_word_cloud/graviz_word_cloud.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'cloud_layout.dart';

final wordCloudMaskExample = ExampleItem.of(
  '带图片遮罩的词云图',
  'assets/previews/charts/text/word_cloud_mask.png',
  sourceCode: exampleSources['charts/text/word_cloud_mask.dart']!,
  builder: (_) => WordCloudView(size: _size, chart: _chart),
);

const _size = Size(959, 468);
final _chart = assetWords('assets/data/alipay/antv-keywords.json', field: 'name').then(
  (words) => wordCloudChart(
    _size,
    words,
    fontScalar: const LinearFontScalar(9, 12),
    angles: const [-90, 0, 0, 90],
    maskAsset: 'assets/data/antv/word-cloud-mask.png',
  ),
);
