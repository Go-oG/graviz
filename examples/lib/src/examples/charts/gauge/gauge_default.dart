import 'package:flutter/painting.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final gaugeDefaultExample = ExampleItem(
  '仪表盘',
  'assets/previews/charts/gauge/gauge_default.png',
  sourceCode: exampleSources['charts/gauge/gauge_default.dart']!,
  option: gaugeOption(
    referenceSize: const Size(968, 680),
    center: const Offset(486, 487),
    radius: 399,
    value: 120,
    ticks: const GaugeTicks(
      interval: 50,
      startOffset: 21,
      length: 8,
      width: 2,
      labelOffset: 45,
      labelStyle: TextStyle(
        color: Color(0xFF4A4A4A),
        fontFamily: 'NotoSansSC',
        fontSize: 24,
        fontWeight: FontWeight.w200,
      ),
    ),
    track: (canvas, arc, value, maximum) =>
        drawGaugeProgress(canvas, arc, value, maximum, width: 34, color: const Color(0xFF3BC27F)),
    pointer: gaugeNeedle(length: 315, width: 8, hubRadius: 20, color: gaugeGreen),
    readout: (canvas, value, _, _) =>
        drawGaugeText(canvas, value.toStringAsFixed(0), const Offset(0, 83), gaugeReadoutStyle.copyWith(fontSize: 40)),
  ),
);
