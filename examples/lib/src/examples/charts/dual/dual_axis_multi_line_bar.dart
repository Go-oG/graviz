import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final dualAxisMultiLineBarExample = ExampleItem(
  '双轴多折线条形图',
  'assets/previews/charts/dual/dual_axis_multi_line_bar.png',
  sourceCode: exampleSources['charts/dual/dual_axis_multi_line_bar.dart']!,
  option: _build(),
);

ChartOption _build() {
  final data = ConstDataProvider(queueData);
  const waitingScale = ScaleSpec(domains: [0, 14], splitCount: 7);
  return ChartOption(
    padding: queueChartPadding,
    legend: queueLegend,
    coord: [
      Cartesian(
        axisStyles: const [
          queueTimeAxis,
          AxisSpec.ofY(
            label: dualAxisLabel,
            tick: dualAxisTick,
            scaleId: 'waiting',
            splitLine: queueGrid,
          ),
          AxisSpec.ofY(
            label: dualAxisLabel,
            tick: dualAxisTick,
            scaleId: 'people',
            align: Align.end,
          ),
        ],
      ),
    ],
    marks: [
      ...queueBars(data, waitingScale: waitingScale),
      LineMark<Map<String, Object?>>(
        encoders: [
          xField('time', scale: queueTimeScale),
          yField('call', scaleId: 'waiting', scale: waitingScale),
          ...queueSeries('call', queueOrange),
        ],
        dataProvider: data,
      ),
      LineMark<Map<String, Object?>>(
        encoders: [
          xField('time', scale: queueTimeScale),
          yField('mock', scaleId: 'people'),
          ...queueSeries('mock', queuePurple),
        ],
        dataProvider: data,
      ),
    ],
  );
}
