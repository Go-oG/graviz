import 'package:flutter/painting.dart';
import 'package:graviz_word_cloud/graviz_word_cloud.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'cloud_layout.dart';

final wordCloudCanvasExample = ExampleItem.of(
  '词云图（Canvas）',
  'assets/previews/charts/text/word_cloud_canvas.png',
  sourceCode: exampleSources['charts/text/word_cloud_canvas.dart']!,
  builder: (_) => WordCloudView(size: _size, chart: _chart),
);

const _size = Size(960, 640);
const _pink = Color(0xFFEC4899);
const _blue = Color(0xFF1677FF);
const _cyan = Color(0xFF06B6D4);
const _teal = Color(0xFF14B8A6);
const _purple = Color(0xFF8B5CF6);
const _indigo = Color(0xFF6366F1);
const _green = Color(0xFF22C55F);
const _orange = Color(0xFFF97316);
const _red = Color(0xFFEF4444);
const _amber = Color(0xFFF5A623);

// 以预览构图为搜索起点，最终位置由词云引擎按实际字形避让。
const _words = [
  (WeightedWord('Graviz', 100), Offset(437, 464), -90, _pink),
  (WeightedWord('Flutter', 92), Offset(211, 344), -90, _teal),
  (WeightedWord('可视化', 85), Offset(342, 187), 90, _purple),
  (WeightedWord('图表', 78), Offset(819, 143), 90, _cyan),
  (WeightedWord('Dart', 72), Offset(153, 178), 90, _pink),
  (WeightedWord('布局', 68), Offset(610, 401), 0, _purple),
  (WeightedWord('Graph', 62), Offset(484, 536), 90, _cyan),
  (WeightedWord('Tree', 56), Offset(316, 90), 0, _cyan),
  (WeightedWord('Force', 50), Offset(466, 276), 0, _blue),
  (WeightedWord('Network', 45), Offset(232, 557), 0, _teal),
  (WeightedWord('Dagre', 40), Offset(44, 177), 90, _indigo),
  (WeightedWord('Chord', 35), Offset(886, 302), 0, _blue),
  (WeightedWord('Sankey', 32), Offset(319, 590), 0, _indigo),
  (WeightedWord('Circular', 28), Offset(134, 73), 0, _red),
  (WeightedWord('MDS', 25), Offset(407, 120), 90, _red),
  (WeightedWord('Radial', 22), Offset(888, 27), 0, _orange),
  (WeightedWord('Hexbin', 20), Offset(336, 309), 0, _pink),
  (WeightedWord('Venn', 18), Offset(801, 253), -90, _cyan),
  (WeightedWord('Treemap', 16), Offset(105, 301), 0, _amber),
  (WeightedWord('Sunburst', 14), Offset(250, 191), 90, _green),
  (WeightedWord('Pack', 13), Offset(291, 148), -90, _purple),
  (WeightedWord('Partition', 12), Offset(435, 166), 90, _blue),
  (WeightedWord('Tidy', 11), Offset(920, 249), -90, _red),
  (WeightedWord('Dendrogram', 10), Offset(557, 357), 0, _teal),
  (WeightedWord('Fishbone', 9), Offset(348, 412), 90, _teal),
  (WeightedWord('MindMap', 8), Offset(940, 500), 90, _teal),
  (WeightedWord('Delaunay', 7), Offset(314, 185), 90, _green),
  (WeightedWord('Voronoi', 6), Offset(241, 50), 0, _teal),
  (WeightedWord('Spatial', 5), Offset(523, 334), 0, _teal),
  (WeightedWord('Geo', 5), Offset(285, 404), 0, _amber),
];

final _chart = wordCloudChart(
  _size,
  [for (final (word, _, _, _) in _words) word],
  fontScalar: const LinearFontScalar(14, 58),
  angles: const [0],
  initialAngles: [for (final (_, _, angle, _) in _words) angle],
  anchors: {for (final (word, anchor, _, _) in _words) word.word: anchor},
  colors: {for (final (word, _, _, color) in _words) word.word: color},
  weight: FontWeight.w600,
  inset: 0,
  wordPadding: 1,
);
