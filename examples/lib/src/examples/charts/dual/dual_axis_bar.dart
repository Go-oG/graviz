import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final dualAxisBarExample = ExampleItem(
  '双轴条形图',
  'assets/previews/charts/dual/dual_axis_bar.png',
  sourceCode: exampleSources['charts/dual/dual_axis_bar.dart']!,
  option: ChartOption(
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
            title: AxisTitle.ofY('Waiting', labelStyle: dualAxisTitleStyle),
            splitLine: queueGrid,
          ),
          AxisSpec.ofY(
            label: dualAxisLabel,
            tick: dualAxisTick,
            scaleId: 'people',
            align: Align.end,
            title: AxisTitle.ofY('People', labelStyle: dualAxisTitleStyle),
          ),
        ],
      ),
    ],
    marks: queueBars(
      ConstDataProvider(queueData),
      waitingScale: const ScaleSpec(domains: [0, 9], nice: false, splitCount: 5),
    ),
  ),
);
