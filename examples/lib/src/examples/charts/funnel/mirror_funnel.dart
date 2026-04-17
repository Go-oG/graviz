import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final mirrorFunnelExample = ExampleItem(
  '对比漏斗图',
  'assets/previews/charts/funnel/mirror_funnel.jpg',
  sourceCode: exampleSources['charts/funnel/mirror_funnel.dart']!,
  option: _mirrorFunnel(),
);

const _stages = [
  (name: '访问', site1: 500, site2: 550),
  (name: '浏览', site1: 400, site2: 420),
  (name: '交互', site1: 300, site2: 280),
  (name: '下单', site1: 200, site2: 150),
  (name: '完成', site1: 100, site2: 80),
];

const _colors = [Color(0xFF1C5AB7), Color(0xFF2A97FF), Color(0xFF4CAEFF), Color(0xFF71C4FF), Color(0xFFBFE9FF)];

ChartOption _mirrorFunnel() {
  final leftMax = _stages.map((stage) => stage.site2).reduce(math.max);
  final rightMax = _stages.map((stage) => stage.site1).reduce(math.max);
  final total = leftMax + rightMax;
  final split = leftMax / total;
  final bands = <shared.FunnelBand>[];
  for (var i = 0; i < _stages.length; i++) {
    final stage = _stages[i];
    final next = i + 1 < _stages.length ? _stages[i + 1] : stage;
    bands.addAll([
      shared.FunnelBand(
        (name: stage.name, value: stage.site2),
        i,
        topLeft: (leftMax - stage.site2) / total,
        topRight: split,
        bottomLeft: (leftMax - next.site2) / total,
        bottomRight: split,
      ),
      shared.FunnelBand(
        (name: stage.name, value: stage.site1),
        i,
        topLeft: split,
        topRight: (leftMax + stage.site1) / total,
        bottomLeft: split,
        bottomRight: (leftMax + next.site1) / total,
      ),
    ]);
  }

  return shared.funnelChart(
    bands,
    stageCount: _stages.length,
    colors: _colors,
    padding: const EdgeInsets.fromLTRB(22, 15, 10, 18),
    plot: (size) => Rect.fromLTWH(0, 0, math.max(0, size.width - 22), size.height),
    separatorWidth: 1,
    legendGap: 6,
    labels: shared.funnelLabels(
      (band, _) => LabelItem('${band.value}', style: band.index == 0 ? _firstLabel : null),
      outside: (band, element) {
        if (band.topLeft != split) return null;
        final width = element.shape.boundary.asRect.width;
        final gap = band.index == _stages.length - 1 ? 25.0 : -math.min(6.0, width * 0.04);
        return shared.rightLabel(element, band.name, gap: gap);
      },
    ),
  );
}

final _firstLabel = shared.insideLabelStyle.copyWith(
  textStyle: shared.insideLabelStyle.textStyle.copyWith(color: const Color(0xFFF5FAFF)),
);
