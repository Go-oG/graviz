import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final quadraticExample = ExampleItem(
  "二项式回归线",
  'assets/previews/analysis/regression/quadratic.png',
  sourceCode: exampleSources['analysis/regression/quadratic.dart']!,
  option: _quadratic(),
);

ChartOption _quadratic() {
  final points = ConstDataProvider(_quadraticData);
  final line = ConstDataProvider(
    _quadraticData,
    transform: [
      shared.polynomialRegression(order: 2, extent: [-4, 4]),
    ],
  );
  return ChartOption(
    marks: [
      shared.pointMark(
        points,
        (row) => row['x'],
        (row) => row['y'],
        xScale: const ScaleSpec(domains: [-4, 4]),
        yScale: const ScaleSpec(domains: [-2, 14]),
      ),
      shared.lineMark(line),
      LineXMark<int>(
        encoders: [Encoder.of(dim: Dim.x, accessor: (e, _) => 0)],
        dataProvider: ConstDataProvider([0]),
      ),
      LineYMark<int>(
        encoders: [Encoder.of(dim: Dim.y, accessor: (e, _) => 0)],
        dataProvider: ConstDataProvider([0]),
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
  );
}

const _quadraticData = <Map<String, Object?>>[
  {'x': -3, 'y': 7.5},
  {'x': -2, 'y': 3},
  {'x': -1, 'y': 0.5},
  {'x': 0, 'y': 1},
  {'x': 1, 'y': 3},
  {'x': 2, 'y': 6},
  {'x': 3, 'y': 14},
];
