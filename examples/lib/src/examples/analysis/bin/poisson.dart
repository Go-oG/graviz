import 'dart:math' as math;

import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final poissonExample = ExampleItem(
  "泊松分布",
  'assets/previews/analysis/bin/poisson.png',
  sourceCode: exampleSources['analysis/bin/poisson.dart']!,
  option: _poisson(),
);

ChartOption _poisson() {
  return ChartOption(
    padding: binPadding,
    coord: [binAxes(yTitle: 'count', yTitleGap: 14)],
    marks: [
      IntervalMark<int>(
        encoders: [
          Encoder.of(
            dim: Dim.x,
            fieldName: 'value',
            accessor: (value, _) => value,
            scale: const ScaleSpec(domains: [310, 475], interval: 50, nice: false, start0: false),
          ),
          countEncoder(Dim.y, scale: const ScaleSpec(interval: 100, nice: false)),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.fill(fillColor: binBlue),
          ),
        ],
        dataProvider: ConstDataProvider(_poissonSamples()),
        shapeBuilder: binColumn,
        transforms: [
          BinXTransform(thresholds: 30, groupBy: const [], reducers: {Dim.y: Reducers.count}),
        ],
      ),
    ],
    interactions: [
      ElementHighlight(),
      TooltipInteraction(shared: false, toolTip: Tooltip()),
    ],
  );
}

List<int> _poissonSamples() {
  final random = math.Random(197);
  final limit = math.exp(-400);

  // 使用固定种子从均值为 400 的泊松分布抽样
  return List.generate(5000, (_) {
    var product = 1.0;
    var count = -1;
    do {
      product *= random.nextDouble();
      count++;
    } while (product >= limit);
    return count;
  });
}
