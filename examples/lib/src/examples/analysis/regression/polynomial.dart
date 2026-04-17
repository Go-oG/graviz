import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final polynomialExample = ExampleItem(
  "多项式回归线",
  'assets/previews/analysis/regression/polynomial.png',
  sourceCode: exampleSources['analysis/regression/polynomial.dart']!,
  option: _polynomial(),
);

ChartOption _polynomial() {
  final points = ConstDataProvider(_polynomialData);
  final line = ConstDataProvider(
    _polynomialData,
    transform: [
      shared.polynomialRegression(order: 3, extent: [0, 8]),
    ],
  );
  return ChartOption(
    marks: [
      shared.pointMark(points, (row) => row['x'], (row) => row['y']),
      shared.lineMark(line, smooth: true),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
  );
}

const _polynomialData = <Map<String, Object?>>[
  {'x': 0, 'y': 140},
  {'x': 1, 'y': 149},
  {'x': 2, 'y': 159.6},
  {'x': 3, 'y': 159},
  {'x': 4, 'y': 155.9},
  {'x': 5, 'y': 169},
  {'x': 6, 'y': 162.9},
  {'x': 7, 'y': 169},
  {'x': 8, 'y': 180},
];
