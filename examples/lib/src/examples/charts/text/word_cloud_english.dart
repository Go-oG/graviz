import 'package:flutter/painting.dart';
import 'package:graviz_word_cloud/graviz_word_cloud.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'cloud_layout.dart';

final wordCloudEnglishExample = ExampleItem.of(
  '英文字符词云图',
  'assets/previews/charts/text/word_cloud_english.webp',
  sourceCode: exampleSources['charts/text/word_cloud_english.dart']!,
  builder: (_) => WordCloudView(size: _size, chart: _chart),
);

// 词频来自 AntV G2 的英文字符词云示例。
const _size = Size(610, 464);
final _chart = assetWords('assets/data/antv/word-cloud-english.json').then(
  (words) => wordCloudChart(
    _size,
    words,
    fontScalar: const LinearFontScalar(9, 65),
    angles: const [-60, -30, 0, 0, 30, 60, 90],
    initialAngles: const [30, 0, 30, -60],
    fontFamily: 'Anton',
    anchors: const {
      'word': Offset(400, 328),
      'words': Offset(240, 204),
      'sprite': Offset(356, 195),
    },
    colors: const {
      'word': Color(0xFF0083FA),
      'words': Color(0xFF00C9C8),
      'sprite': Color(0xFFF88855),
    },
  ),
);
