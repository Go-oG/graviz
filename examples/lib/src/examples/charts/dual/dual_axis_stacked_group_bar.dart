import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final dualAxisStackedGroupBarExample = ExampleItem(
  '双轴堆叠分组条形图',
  'assets/previews/charts/dual/dual_axis_stacked_group_bar.png',
  sourceCode: exampleSources['charts/dual/dual_axis_stacked_group_bar.dart']!,
  option: _build(),
);

ChartOption _build() {
  final data = ConstDataProvider(queueData);
  const leftScale = ScaleSpec(domains: [0, 20], splitCount: 4);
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
            scaleId: 'left',
            splitLine: queueGrid,
          ),
          AxisSpec.ofY(
            label: dualAxisLabel,
            tick: dualAxisTick,
            scaleId: 'mock',
            align: Align.end,
            title: AxisTitle.ofY('mock', labelStyle: dualAxisTitleStyle),
            splitLine: queueGrid,
          ),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        encoders: [
          xField('time', scale: queueTimeScale),
          yField('value', scaleId: 'left', scale: leftScale),
          styleField(
            'key',
            scale: const ScaleSpec(domains: ['call', 'waiting'], ranges: [queueBlue, queueTeal]),
          ),
          seriesField('key'),
        ],
        transforms: const [StackMarkTransform(), _StackGroupDodge()],
        dataProvider: ConstDataProvider(
          queueData,
          transform: const [
            FoldTransform({'call', 'waiting'}),
          ],
        ),
      ),
      IntervalMark<Map<String, Object?>>(
        encoders: [
          xField('time', scale: queueTimeScale),
          yField('people', scaleId: 'left', scale: leftScale),
          ...queueSeries('people', queueOrange),
        ],
        transforms: const [_StackGroupDodge()],
        dataProvider: data,
      ),
      IntervalMark<Map<String, Object?>>(
        encoders: [
          xField('time', scale: queueTimeScale),
          yField(
            'mock',
            scaleId: 'mock',
            scale: const ScaleSpec(domains: [0, 5], splitCount: 5),
          ),
          ...queueSeries('mock', queuePurple),
        ],
        transforms: const [_StackGroupDodge()],
        dataProvider: data,
      ),
    ],
  );
}

// The two stacked series share a slot while keeping separate legend entries.
class _StackGroupDodge extends DodgeTransform {
  const _StackGroupDodge();

  @override
  void apply(List<Datum> input) {
    final stacked = <Datum, SeriesKey?>{};
    for (final datum in input) {
      switch (datum.rowDimData(Dim.series)) {
        case 'call' || 'waiting':
          stacked[datum] = datum.series;
          datum.series = const SeriesKey(dim: Dim.series, index: 0, value: 'stack');
      }
    }
    super.apply(input);
    for (final entry in stacked.entries) {
      entry.key.series = entry.value;
    }
  }
}
