import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final sunburstInteractionExample = ExampleItem(
  '旭日图交互配置',
  'assets/previews/relationships/sunburst/sunburst_interaction.png',
  sourceCode: exampleSources['relationships/sunburst/sunburst_interaction.dart']!,
  option: shared.sunburstChart(
    labels: true,
    tooltip: Tooltip(
      item: TooltipItemSpec.mapper(_tooltipItem),
      itemBuilder: _tooltipContent,
      minWidth: 120,
      maxWidth: 120,
      gap: const Offset(12, 4),
      padding: const EdgeInsets.all(12),
      titleStyle: const TextStyle(color: Color(0xFF858A91), fontFamily: 'NotoSansSC', fontSize: 12),
      itemDescStyle: const TextStyle(color: Color(0xFF181B20), fontFamily: 'NotoSansSC', fontSize: 12),
      decoration: const BoxDecoration(
        color: Color(0xFAFFFFFF),
        borderRadius: BorderRadius.all(Radius.circular(4)),
        boxShadow: [BoxShadow(color: Color(0x20000000), blurRadius: 12, offset: Offset(0, 4))],
      ),
    ),
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
    stateResolver: (states) => states?.contains(NodeState.active) == true ? const _ActiveOutline() : null,
  ),
);

TooltipItem _tooltipItem(Context context, MarkView _, MarkElement element, Tooltip tooltip) {
  final leaf = element as LeafElement;
  final node = leaf.datum.origin as shared.SunburstNode;
  final value = node.data['sum'];
  return TooltipItem(
    title: node.data['label'].toString(),
    desc: value.toString(),
    value: value,
    style: leaf.style,
    shape: ShapeSpec.circle,
    element: leaf,
    markIndex: leaf.datum.markIndex,
    titleStyle: tooltip.getTitleStyle(context),
    descStyle: tooltip.getItemDescStyle(context),
  );
}

Widget _tooltipContent(TooltipItem item, int _) => Column(
  mainAxisSize: MainAxisSize.min,
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(item.title, style: item.titleStyle),
    const SizedBox(height: 4),
    Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: item.style.pickColor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        const Text(
          'sum',
          style: TextStyle(color: Color(0xFF55595F), fontFamily: 'NotoSansSC', fontSize: 12),
        ),
        const Spacer(),
        Text(item.desc, style: item.descStyle),
      ],
    ),
  ],
);

class _ActiveOutline implements StyleFilter {
  const _ActiveOutline();

  @override
  Paint apply(Paint paint) {
    if (paint.style == PaintingStyle.stroke) {
      paint
        ..color = const Color(0xFFF44850)
        ..strokeWidth = 1;
    }
    return paint;
  }
}
