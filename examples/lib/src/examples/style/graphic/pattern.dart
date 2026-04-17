import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final patternExample = ExampleItem(
  '配置纹理',
  'assets/previews/style/graphic/pattern.png',
  sourceCode: exampleSources['style/graphic/pattern.dart']!,
  option: ChartOption(
    padding: const EdgeInsets.fromLTRB(34, 14, 26, 14),
    legend: const Legend(show: false),
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(
            title: AxisTitle('genre', align: Align.center, labelStyle: _axisTitle),
            label: AxisLabel(style: _axisLabel),
            tick: null,
          ),
          AxisSpec.ofY(
            title: AxisTitle.ofY('sold', labelStyle: _axisTitle),
            label: AxisLabel(style: _axisLabel),
            splitLine: SplitLine(dash: [3, 4]),
            tick: null,
          ),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        animation: AnimationSpec.none,
        shapeBuilder: (_, _, desc) {
          final rect = desc.boundary.asRect;
          final dots = Path();
          for (var y = rect.top + 4; y < rect.bottom + 4; y += 9) {
            for (var x = rect.left + 4; x < rect.right + 4; x += 9) {
              dots.addOval(Rect.fromCircle(center: Offset(x, y), radius: 2.8));
            }
          }
          return CustomShape(
            position: rect.center,
            shapeSize: rect.size,
            drawCall: (canvas, _, style, _, _) {
              canvas
                ..save()
                ..clipRect(rect)
                ..drawRect(rect, Paint()..color = style.fillColor!)
                ..drawPath(dots, Paint()..color = const Color(0xffa9aaab))
                ..restore();
            },
          );
        },
        dataProvider: ConstDataProvider(const [
          {'genre': 'Sports', 'sold': 26},
          {'genre': 'Strategy', 'sold': 115},
          {'genre': 'Action', 'sold': 120},
          {'genre': 'Shooter', 'sold': 350},
          {'genre': 'Other', 'sold': 150},
        ]),
        encoders: [
          xField('genre'),
          yField('sold', scale: const ScaleSpec(domains: [0, 350], nice: false, splitCount: 7)),
          Encoder.valueOf(dim: Dim.style, value: _barStyle),
        ],
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction()],
  ),
);

const _axisLabel = LabelStyle(
  textStyle: TextStyle(color: Color(0xff90969b), fontSize: 14, fontFamily: 'NotoSansSC'),
);

const _barStyle = PaintStyle.fill(fillColor: Color(0xfff5f5f5));

const _axisTitle = LabelStyle(
  textStyle: TextStyle(color: Color(0xff303030), fontSize: 13, fontFamily: 'NotoSansSC'),
);
