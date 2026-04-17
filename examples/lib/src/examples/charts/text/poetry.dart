import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final poetryExample = ExampleItem.of(
  '诗词可视化',
  'assets/previews/charts/text/poetry.png',
  sourceCode: exampleSources['charts/text/poetry.dart']!,
  builder: (_) => fittedTextChart(const Size(949, 601), _poetryChart),
);

const _lines = [
  'This Is Just To Say',
  'William Carlos Williams, 1934',
  '',
  'I have eaten',
  'the plums',
  'that were in',
  'the icebox',
  '',
  'and which',
  'you were probably',
  'saving',
  'for breakfast',
  '',
  'Forgive me',
  'they were delicious',
  'so sweet',
  'and so cold',
];

final _poetryChart = textChart([
  positionedText(
    ConstDataProvider(_lines),
    text: (line, _) => line,
    position: (_, index) => Offset(472.5, 44 + 31.75 * index),
    style: (_, index) => LabelStyle(
      textStyle: TextStyle(
        fontFamily: textFont,
        fontSize: 16,
        color: Palette.interpolateYlGnBu(1 - index / (_lines.length - 1)),
      ),
    ),
  ),
]);
