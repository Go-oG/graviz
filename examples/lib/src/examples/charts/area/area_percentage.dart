import '../../../model/base.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';
import 'shared.dart';

const _years = ['1750', '1800', '1850', '1900', '1950', '1999', '2050'];
const _population = {
  'Asia': [502, 635, 809, 947, 1402, 3634, 5268],
  'Africa': [106, 107, 111, 133, 221, 767, 1766],
  'Europe': [163, 203, 276, 408, 547, 729, 628],
};

final _populationShares = [
  for (final entry in _population.entries)
    for (var i = 0; i < _years.length; i++)
      <String, Object>{'country': entry.key, 'year': _years[i], 'value': entry.value[i]},
];

final areaPercentageExample = ExampleItem(
  "百分比堆叠面积图",
  'assets/previews/charts/area/area_percentage.png',
  sourceCode: exampleSources['charts/area/area_percentage.dart']!,
  option: _buildPercentStackedArea(),
);

ChartOption _buildPercentStackedArea() {
  final data = ConstDataProvider(_populationShares);
  final encoders = [
    ...xyFields<Map<String, Object>>(
      'year',
      'value',
      yScale: const ScaleSpec(domains: [0, 1], interval: 0.2),
    ),
    styleField<Map<String, Object>>('country'),
  ];
  const transforms = [StackMarkTransform(), NormalizeMarkTransform()];
  return ChartOption(
    padding: areaPadding,
    legend: const Legend(icon: ShapeSpec.rect),
    coord: [
      Cartesian(
        axisStyles: [
          AxisSpec.ofY(
            label: AxisLabel(formatter: (value) => '${((value as num) * 100).round()}%'),
            splitLine: const SplitLine(dash: [3, 3]),
          ),
        ],
      ),
    ],
    marks: [
      AreaMark<Map<String, Object>>(
        encoders: [
          ...encoders,
          Encoder.valueOf(dim: Dim.opacity, value: 0.3),
        ],
        dataProvider: data,
        transforms: transforms,
      ),
      LineMark<Map<String, Object>>(encoders: encoders, dataProvider: data, transforms: transforms),
    ],
  );
}
