import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final pyramidExample = ExampleItem(
  '金字塔图',
  'assets/previews/charts/funnel/pyramid.png',
  sourceCode: exampleSources['charts/funnel/pyramid.dart']!,
  option: shared.funnelChart(
    shared.funnelBands(shared.shoppingStages, pointed: true),
    stageCount: shared.shoppingStages.length,
    padding: const EdgeInsets.fromLTRB(30, 29, 20, 32),
    plot: (size) => Rect.fromLTWH(0, 0, math.max(0, size.width - 90), size.height),
    labels: shared.funnelLabels(
      _percentLabel,
      outside: (band, element) => shared.rightLabel(element, '${band.name} ${band.value}'),
    ),
  ),
);

LabelItem _percentLabel(shared.FunnelBand band, MarkElement element) {
  final text = '${(100 * band.value / shared.shoppingStages.first.value).toStringAsFixed(1)}%';
  const base = shared.insideLabelStyle;
  final box = element.shape.boundary.asRect;
  final textWidth = base.measure(text).width;
  if (band.bottomLeft != band.bottomRight || box.width <= 0 || textWidth <= box.width * 0.4) {
    return LabelItem(text);
  }

  final fontScale = math.min(1.0, box.width * 0.78 / textWidth);
  final style = base.copyWith(textScale: fontScale);
  final size = style.measure(text);
  // 尖尾变窄时将百分比移到三角形较宽的位置
  final inset = (1 - size.width / box.width) * box.height - size.height / 2;
  final center = inset.clamp(math.min(size.height / 2, box.height / 2), box.height / 2);
  return LabelItem(text, style: style, offset: Offset(0, center - box.height / 2));
}
