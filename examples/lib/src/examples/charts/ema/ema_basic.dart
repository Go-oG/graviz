import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final emaBasicExample = ExampleItem(
  '基础平滑图',
  'assets/previews/charts/ema/ema_basic.png',
  sourceCode: exampleSources['charts/ema/ema_basic.dart']!,
  option: _buildEmaChart(),
);

typedef _Sample = ({double y, double emaY});

ChartOption _buildEmaChart() {
  const values = [30.0, 80.0, 45.0, 90.0, 20.0, 60.0, 30.0, 85.0, 40.0, 70.0];
  final ema = EMATracker<double>((value) => value, alpha: 0.4)..addAll(values);
  final smoothed = ema.values;
  final data = ConstDataProvider<_Sample>([
    for (var i = 0; i < values.length; i++) (y: values[i], emaY: smoothed[i]),
  ]);
  final x = Encoder<_Sample>.of(
    dim: Dim.x,
    fieldName: 'x',
    accessor: (_, index) => index,
    scale: const ScaleSpec(nice: false),
  );
  const yScale = ScaleSpec(start0: false, nice: false, splitCount: 7);

  const labelStyle = LabelStyle(
    textStyle: TextStyle(color: Color(0x731D2129), fontSize: 12, fontFamily: 'NotoSansSC'),
  );
  const titleStyle = LabelStyle(
    textStyle: TextStyle(color: Color(0xE51D2129), fontSize: 12, fontFamily: 'NotoSansSC'),
  );
  const gridStyle = PaintStyle.stroke(strokeColor: Color(0x1A1D2129));
  const grid = SplitLine(dash: [3.5, 3.5], s1: gridStyle, s2: gridStyle);
  const tick = AxisTick(
    inside: false,
    tick: MainTick(inside: false, style: PaintStyle.stroke(strokeColor: Color(0x731D2129))),
  );

  return ChartOption(
    padding: const EdgeInsets.fromLTRB(8, 16, 16, 16),
    theme: ChartTheme.light.copyWith(background: const Color(0x00000000)),
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(
            title: AxisTitle('x', align: Align.center, nameGap: 10, labelStyle: titleStyle),
            label: AxisLabel(padding: 4, style: labelStyle),
            tick: tick,
            splitLine: grid,
          ),
          AxisSpec.ofY(
            title: AxisTitle.ofY('emaY', nameGap: 20, labelStyle: titleStyle),
            label: AxisLabel(padding: 6, style: labelStyle),
            tick: tick,
            splitLine: grid,
          ),
        ],
      ),
    ],
    marks: [
      LineMark<_Sample>(
        dataProvider: data,
        dash: const [4, 2],
        encoders: [
          x,
          Encoder.of(dim: Dim.y, fieldName: 'y', accessor: (sample, _) => sample.y, scale: yScale),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(strokeColor: Color(0xFFCCCCCC), strokeWidth: 1),
          ),
        ],
      ),
      LineMark<_Sample>(
        dataProvider: data,
        encoders: [
          x,
          Encoder.of(
            dim: Dim.y,
            fieldName: 'emaY',
            accessor: (sample, _) => sample.emaY,
            scale: yScale,
          ),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(strokeColor: Color(0xFFFF9900), strokeWidth: 2),
          ),
        ],
      ),
    ],
    toolTip: const Tooltip(
      item: FieldTooltipItemSpec(titleDim: Dim.y, valueDim: Dim.y),
    ),
    interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
  );
}
