import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final intervalExample = ExampleItem(
  '手绘条形图',
  'assets/previews/style/rough/interval.png',
  sourceCode: exampleSources['style/rough/interval.dart']!,
  option: ChartOption(
    padding: const EdgeInsets.fromLTRB(22, 14, 20, 12),
    legend: const Legend(icon: ShapeSpec.rect, margin: EdgeInsets.only(bottom: 10)),
    coord: [
      Cartesian(
        axisStyles: [
          const AxisSpec.ofX(
            title: AxisTitle('month', align: Align.center, labelStyle: _axisTitle),
            label: AxisLabel(style: _axisLabel),
            tick: null,
          ),
          AxisSpec.ofY(
            title: const AxisTitle.ofY('end, start', labelStyle: _axisTitle),
            label: AxisLabel(style: _axisLabel, formatter: _compact),
            tick: null,
          ),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        animation: AnimationSpec.none,
        tileCache: false,
        dataProvider: ConstDataProvider(_waterfall()),
        encoders: [
          xField('month', scale: const ScaleSpec(innerPadding: 0.05)),
          yField(
            'range',
            scale: const ScaleSpec(domains: [0, 3240000], nice: false, interval: 500000),
          ),
          styleField(
            'change',
            scale: const ScaleSpec(
              domains: ['Increase', 'Decrease', 'Total'],
              ranges: [Color(0xff3189ff), Color(0xff26bfc6), Color(0xfff58b4e)],
            ),
          ),
        ],
        shapeBuilder: (_, _, desc) {
          if (desc.datum == null) return null; // 图例图标没有数据行。
          final rect = desc.boundary.asRect;
          final random = math.Random(desc.datum!.index);
          final outline = Path()..moveTo(rect.left, rect.top);
          for (final point in [rect.topRight, rect.bottomRight, rect.bottomLeft, rect.topLeft]) {
            outline.lineTo(
              point.dx + random.nextDouble() * 2.6 - 1.3,
              point.dy + random.nextDouble() * 2.6 - 1.3,
            );
          }
          outline.close();
          final hatches = Path();
          for (var x = rect.left - rect.height; x <= rect.right + 5; x += 9) {
            hatches
              ..moveTo(x, rect.bottom + 4)
              ..lineTo(x + rect.height * 0.82 + 3, rect.top - 4)
              ..moveTo(x + 2, rect.bottom + 5)
              ..lineTo(x + rect.height * 0.82 + 5, rect.top - 4);
          }
          return CustomShape(
            position: rect.center,
            shapeSize: rect.inflate(3).size,
            drawCall: (canvas, _, style, _, _) {
              final ink = Paint()
                ..color = style.fillColor!
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.4
                ..strokeCap = StrokeCap.round;
              canvas
                ..save()
                ..clipRect(rect.inflate(2.6))
                ..drawPath(hatches, ink)
                ..restore()
                ..drawPath(outline, ink..strokeWidth = 1.8);
            },
          );
        },
      ),
    ],
    interactions: [LegendFilter(), ElementHighlight(), TooltipInteraction()],
  ),
);

const _axisLabel = LabelStyle(
  textStyle: TextStyle(color: Color(0xff91969d), fontSize: 11, fontFamily: 'NotoSansSC'),
);

String? _compact(Object? value) {
  if (value is! num) return null;
  if (value == 0) return '0';
  if (value < 1000000) return '${(value / 1000).round()}K';
  return '${(value / 1000000).toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '')}M';
}

List<Map<String, Object?>> _waterfall() {
  const months = [
    'Jan.',
    'Feb.',
    'Mar.',
    'Apr.',
    'May',
    'Jun',
    'Jul.',
    'Aug.',
    'Sep.',
    'Oct.',
    'Nov.',
    'Dec.',
  ];
  const changes = [
    387264,
    769712,
    635995,
    -206995,
    -135948,
    -265982,
    428920,
    361118,
    -228494,
    -299583,
    607760,
    1103188,
  ];
  var total = 0;
  final rows = <Map<String, Object?>>[];
  for (final (index, change) in changes.indexed) {
    final start = total;
    total += change;
    rows.add({
      'month': months[index],
      'range': [start, total],
      'change': change > 0 ? 'Increase' : 'Decrease',
    });
  }
  rows.add({
    'month': 'Total',
    'range': [0, total],
    'change': 'Total',
  });
  return rows;
}

const _axisTitle = LabelStyle(
  textStyle: TextStyle(color: Color(0xff303030), fontSize: 12, fontFamily: 'NotoSansSC'),
);
