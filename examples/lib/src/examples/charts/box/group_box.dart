import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final groupBoxExample = ExampleItem(
  '预处理分组箱线图',
  'assets/previews/charts/box/group_box.png',
  sourceCode: exampleSources['charts/box/group_box.dart']!,
  option: _groupBox(),
);

ChartOption _groupBox() {
  const species = ['I. setosa', 'I. versicolor', 'I. virginica'];
  return ChartOption(
    marks: [
      shared.boxMark(
        ConstDataProvider(_irisBoxData),
        xField: 'type',
        yField: 'bin',
        seriesField: 'Species',
        categoryScale: const ScaleSpec(innerPadding: 0.25, outerPadding: 0.125),
        valueScale: const ScaleSpec(domains: [0, 7.9], nice: false, interval: 2),
        colors: shared.boxColors(species),
        transforms: const [DodgeTransform(padding: 0.4)],
      ),
    ],
    coord: [shared.boxAxes(categoryTitle: 'type', valueTitle: 'bin')],
    padding: shared.boxPadding,
    legend: shared.boxLegend(species),
    theme: shared.boxTheme,
    interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
    toolTip: Tooltip(confine: true),
  );
}

const List<Map<String, Object?>> _irisBoxData = [
  {
    'Species': 'I. setosa',
    'type': 'SepalLength',
    'value': 5.1,
    'bin': [4.3, 4.8, 5, 5.2, 5.8],
  },
  {
    'Species': 'I. setosa',
    'type': 'SepalWidth',
    'value': 3.5,
    'bin': [2.3, 3.2, 3.4, 3.7, 4.4],
  },
  {
    'Species': 'I. setosa',
    'type': 'PetalLength',
    'value': 1.4,
    'bin': [1, 1.4, 1.5, 1.6, 1.9],
  },
  {
    'Species': 'I. setosa',
    'type': 'PetalWidth',
    'value': 0.2,
    'bin': [0.1, 0.2, 0.2, 0.3, 0.6],
  },
  {
    'Species': 'I. versicolor',
    'type': 'SepalLength',
    'value': 7,
    'bin': [4.9, 5.6, 5.9, 6.3, 7],
  },
  {
    'Species': 'I. versicolor',
    'type': 'SepalWidth',
    'value': 3.2,
    'bin': [2, 2.5, 2.8, 3, 3.4],
  },
  {
    'Species': 'I. versicolor',
    'type': 'PetalLength',
    'value': 4.7,
    'bin': [3, 4, 4.35, 4.6, 5.1],
  },
  {
    'Species': 'I. versicolor',
    'type': 'PetalWidth',
    'value': 1.4,
    'bin': [1, 1.2, 1.3, 1.5, 1.8],
  },
  {
    'Species': 'I. virginica',
    'type': 'SepalLength',
    'value': 6.3,
    'bin': [4.9, 6.2, 6.5, 6.9, 7.9],
  },
  {
    'Species': 'I. virginica',
    'type': 'SepalWidth',
    'value': 3.3,
    'bin': [2.2, 2.8, 3, 3.2, 3.8],
  },
  {
    'Species': 'I. virginica',
    'type': 'PetalLength',
    'value': 6,
    'bin': [4.5, 5.1, 5.55, 5.9, 6.9],
  },
  {
    'Species': 'I. virginica',
    'type': 'PetalWidth',
    'value': 2.5,
    'bin': [1.4, 1.8, 2, 2.3, 2.5],
  },
];
