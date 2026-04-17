import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final pyramidForwardExample = ExampleItem(
  '正向金字塔图',
  'assets/previews/charts/funnel/pyramid_forward.png',
  sourceCode: exampleSources['charts/funnel/pyramid_forward.dart']!,
  option: shared.funnelChart(
    shared.funnelBands(_stages, forward: true),
    stageCount: _stages.length,
    padding: shared.compactPadding,
    colors: shared.pyramidColors,
    labels: shared.funnelLabels(_percentLabel),
  ),
);

const _stages = <shared.FunnelStage>[
  (name: '顶层', value: 5),
  (name: '中上层', value: 10),
  (name: '中等', value: 20),
  (name: '中下层', value: 25),
  (name: '底层', value: 40),
];

final _label = shared.insideLabelStyle.copyWith(
  textStyle: shared.insideLabelStyle.textStyle.copyWith(color: const Color(0xFFFFFFFF)),
);

LabelItem _percentLabel(shared.FunnelBand band, MarkElement element) {
  final box = element.shape.boundary.asRect;
  var offset = 7.0;
  if (band.index == 0 && box.width > 0) {
    final labelFraction = _label.measure(band.name).width / box.width;
    final minOffset = (labelFraction - 0.5) * box.height + 15;
    offset = minOffset.clamp(7.0, math.max(7.0, box.height / 2 - 15));
  }
  return LabelItem('${band.name}\n${band.value}%', style: _label, offset: Offset(0, offset));
}
