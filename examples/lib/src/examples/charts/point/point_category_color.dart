import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final pointCategoryColorExample = ExampleItem(
  '按类别着色的散点图',
  'assets/previews/charts/point/point_category_color.png',
  sourceCode: exampleSources['charts/point/point_category_color.dart']!,
  option: _example(),
);

ChartOption _example() {
  return ChartOption(
    marks: [
      PointMark<Map<String, Object>>(
        encoders: [
          xField('Sepal.Length'),
          yField('Sepal.Width'),
          styleField('Species'),
          Encoder.valueOf(dim: Dim.shape, value: ShapeSpec.circle),
        ],
        dataProvider: ConstDataProvider(_irisRows),
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
  );
}

const _irisRows = <Map<String, Object>>[
  {
    'Sepal.Length': 5.1,
    'Sepal.Width': 3.5,
    'Petal.Length': 1.4,
    'Petal.Width': 0.2,
    'Species': 'setosa',
  },
  {
    'Sepal.Length': 4.9,
    'Sepal.Width': 3.0,
    'Petal.Length': 1.4,
    'Petal.Width': 0.2,
    'Species': 'setosa',
  },
  {
    'Sepal.Length': 4.7,
    'Sepal.Width': 3.2,
    'Petal.Length': 1.3,
    'Petal.Width': 0.2,
    'Species': 'setosa',
  },
  {
    'Sepal.Length': 4.6,
    'Sepal.Width': 3.1,
    'Petal.Length': 1.5,
    'Petal.Width': 0.2,
    'Species': 'setosa',
  },
  {
    'Sepal.Length': 5.0,
    'Sepal.Width': 3.6,
    'Petal.Length': 1.4,
    'Petal.Width': 0.2,
    'Species': 'setosa',
  },
  {
    'Sepal.Length': 5.4,
    'Sepal.Width': 3.9,
    'Petal.Length': 1.7,
    'Petal.Width': 0.4,
    'Species': 'setosa',
  },
];
