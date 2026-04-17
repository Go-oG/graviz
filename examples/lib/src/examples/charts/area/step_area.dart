import '../../../data/common.dart';
import '../../../model/base.dart';
import 'package:flutter/painting.dart' show Color, Offset, TextStyle;
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final stepAreaExample = ExampleItem(
  "阶梯面积图",
  'assets/previews/charts/area/step_area.png',
  sourceCode: exampleSources['charts/area/step_area.dart']!,
  option: _buildStepArea(),
);

///阶梯面积图
ChartOption _buildStepArea() {
  final dp = ConstDataProvider(CommonDatas.data12);
  final encoders = xyFields<Map<String, Object>>(
    'year',
    'value',
    yScale: const ScaleSpec(nice: false, interval: 5000),
  );
  return ChartOption(
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(
            title: AxisTitle('year', labelStyle: areaAxisTitleStyle, align: Align.center),
            label: areaAxisLabel,
          ),
          AxisSpec.ofY(
            title: AxisTitle.ofY('value', labelStyle: areaAxisTitleStyle),
            label: areaAxisLabel,
            splitLine: areaGrid,
          ),
        ],
      ),
    ],
    padding: areaPadding,
    marks: [
      AreaMark<Map<String, Object>>(
        lineStyle: const _MidpointStep(),
        encoders: [
          ...encoders,
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.fill(fillColor: Color(0x664091F7)),
          ),
        ],
        dataProvider: dp,
      ),
      LineMark<Map<String, Object>>(
        lineStyle: const _MidpointStep(),
        encoders: [
          ...encoders,
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(strokeColor: Color(0xFF4091F7)),
          ),
        ],
        dataProvider: dp,
      ),
      TextMark<Map<String, Object>>(
        encoders: [
          ...encoders,
          fieldEncoder(dim: Dim.label, field: 'value'),
        ],
        dataProvider: dp,
        clip: false,
        style: (_, _) => const LabelStyle(
          textStyle: TextStyle(fontFamily: 'NotoSansSC', fontSize: 10, color: Color(0xFF303540)),
        ),
      ),
    ],
  );
}

class _MidpointStep implements LineStyle {
  const _MidpointStep();

  @override
  List<Curve> apply(List<Offset> points) {
    if (points.length < 2) return const [];
    final stepped = [points.first];
    for (var i = 1; i < points.length; i++) {
      final previous = points[i - 1];
      final current = points[i];
      final midpoint = (previous.dx + current.dx) / 2;
      stepped.addAll([Offset(midpoint, previous.dy), Offset(midpoint, current.dy), current]);
    }
    return const NormalLineStyle().apply(stepped);
  }
}
