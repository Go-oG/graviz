import 'dart:math' as math;

import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final pointExample = ExampleItem(
  '手绘散点图',
  'assets/previews/style/rough/point.png',
  sourceCode: exampleSources['style/rough/point.dart']!,
  option: ChartOption(
    padding: const EdgeInsets.fromLTRB(22, 14, 22, 12),
    legend: const Legend(icon: ShapeSpec.circle, margin: EdgeInsets.only(bottom: 12)),
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(
            title: AxisTitle('height', align: Align.center, labelStyle: _axisTitle),
            label: AxisLabel(style: _axisLabel),
            tick: null,
          ),
          AxisSpec.ofY(
            title: AxisTitle.ofY('weight', labelStyle: _axisTitle),
            label: AxisLabel(style: _axisLabel),
            tick: null,
          ),
        ],
      ),
    ],
    marks: [
      PointMark<Map<String, Object?>>(
        animation: AnimationSpec.none,
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/6b4aa721-b039-49b9-99d8-540b3f87d339.json',
        ),
        encoders: [
          xField(
            'height',
            scale: const ScaleSpec(domains: [147, 199], start0: false, nice: false, interval: 10),
          ),
          yField(
            'weight',
            scale: const ScaleSpec(domains: [40, 121], start0: false, nice: false, interval: 20),
          ),
          Encoder.valueOf(dim: Dim.width, value: 7),
          Encoder.valueOf(dim: Dim.height, value: 7),
          styleField(
            'gender',
            scale: const ScaleSpec(
              domains: ['female', 'male'],
              ranges: [
                PaintStyle.stroke(strokeColor: Color(0xff3387ff), strokeWidth: 1.15),
                PaintStyle.stroke(strokeColor: Color(0xff17bec4), strokeWidth: 1.15),
              ],
            ),
          ),
        ],
        shapeBuilder: (_, _, desc) {
          if (desc.datum == null) return null; // 图例图标没有数据行。
          final rect = desc.boundary.asRect;
          final random = math.Random(desc.datum!.index);
          final loop = Path();
          for (var i = 0; i <= 8; i++) {
            final angle = (i + 0.3 * random.nextDouble()) * math.pi / 4;
            final radius = rect.shortestSide * (0.35 + random.nextDouble() * 0.19);
            final point = rect.center + Offset(math.cos(angle), math.sin(angle)) * radius;
            if (i == 0) {
              loop.moveTo(point.dx, point.dy);
            } else {
              loop.lineTo(point.dx, point.dy);
            }
          }
          return CustomShape(
            position: rect.center,
            shapeSize: rect.size,
            drawCall: (canvas, _, style, _, _) => canvas.drawPath(loop, style.asPaint(true)),
          );
        },
      ),
    ],
    interactions: [LegendFilter(), ElementHighlight(), TooltipInteraction()],
  ),
);

const _axisLabel = LabelStyle(
  textStyle: TextStyle(color: Color(0xff92989f), fontSize: 11, fontFamily: 'NotoSansSC'),
);

const _axisTitle = LabelStyle(
  textStyle: TextStyle(color: Color(0xff303030), fontSize: 12, fontFamily: 'NotoSansSC'),
);
