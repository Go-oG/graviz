import 'package:flutter/painting.dart';
import 'package:graviz_word_cloud/graviz_word_cloud.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'cloud_layout.dart';

final wordCloudExample = ExampleItem.of(
  '词云图',
  'assets/previews/charts/text/word_cloud.png',
  sourceCode: exampleSources['charts/text/word_cloud.dart']!,
  builder: (_) => WordCloudView(size: _size, chart: _chart),
);

const _size = Size(653, 408);
final _chart = assetWords('assets/data/antv/philosophy-word.json').then(
  (words) => wordCloudChart(
    _size,
    words,
    fontScalar: const LinearFontScalar(12, 28),
    angles: const [-90, 0, 0, 90],
    initialAngles: const [0, 90, 90, 0],
    anchors: const {'事物': Offset(355, 280), '感官': Offset(430, 221), '阶段': Offset(304, 299)},
    colors: const {'事物': Color(0xFF0083FA), '感官': Color(0xFF00C9C8), '阶段': Color(0xFFF88855)},
  ),
);
