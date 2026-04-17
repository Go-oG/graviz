import 'package:flutter/painting.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

const gaugeScoreBands = [
  GaugeBand(100, Color(0xFFF66E53)),
  GaugeBand(200, Color(0xFFF9B127)),
  GaugeBand(400, Color(0xFF29871A)),
];

final gaugeCustomColorExample = ExampleItem(
  '自定义仪表盘颜色',
  'assets/previews/charts/gauge/gauge_custom_color.png',
  sourceCode: exampleSources['charts/gauge/gauge_custom_color.dart']!,
  option: coloredGaugeOption(value: 159, bands: gaugeScoreBands),
);
