import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final stemLeafExample = ExampleItem.of(
  '茎叶图',
  'assets/previews/charts/text/stem_leaf.png',
  sourceCode: exampleSources['charts/text/stem_leaf.dart']!,
  builder: (_) => fittedTextChart(const Size(1000, 600), _stemLeafChart),
);

const _classA = [
  45,
  47,
  48,
  52,
  53,
  55,
  56,
  57,
  59,
  62,
  63,
  64,
  65,
  66,
  67,
  68,
  69,
  71,
  72,
  73,
  74,
  75,
  76,
  77,
  78,
];
const _classB = [
  43,
  44,
  46,
  51,
  54,
  55,
  58,
  59,
  61,
  62,
  63,
  64,
  65,
  66,
  67,
  68,
  72,
  73,
  74,
  75,
  76,
  77,
  79,
  82,
];

const _leafStyle = LabelStyle(
  textStyle: TextStyle(fontFamily: textFont, fontSize: 14, color: textInk),
);
const _stemStyle = LabelStyle(
  textStyle: TextStyle(
    fontFamily: textFont,
    fontSize: 18,
    color: textInk,
    fontWeight: FontWeight.w700,
  ),
);
const _headerStyle = LabelStyle(
  textStyle: TextStyle(
    fontFamily: textFont,
    fontSize: 14,
    color: textInk,
    fontWeight: FontWeight.w700,
  ),
);

typedef _Label = ({String text, Offset position, LabelStyle style});

ChartOption _build() {
  final stems = <int, ({List<int> left, List<int> right})>{};
  for (final (classIndex, scores) in [_classA, _classB].indexed) {
    for (final score in scores) {
      final leaves = stems.putIfAbsent(score ~/ 10, () => (left: [], right: []));
      (classIndex == 0 ? leaves.left : leaves.right).add(score % 10);
    }
  }
  final labels = <_Label>[
    (text: 'A班', position: const Offset(415, 16), style: _headerStyle),
    (text: 'B班', position: const Offset(560, 16), style: _headerStyle),
  ];
  for (final (row, stem) in (stems.keys.toList()..sort()).indexed) {
    final y = 110.5 + row * 94.75;
    final (:left, :right) = stems[stem]!;
    left.sort((a, b) => b.compareTo(a));
    right.sort();
    labels.add((text: '$stem', position: Offset(490, y), style: _stemStyle));
    labels.addAll([
      for (final (i, leaf) in left.indexed)
        (text: '$leaf', position: Offset(417.5 - i * 33.9, y), style: _leafStyle),
      for (final (i, leaf) in right.indexed)
        (text: '$leaf', position: Offset(548.5 + i * 33.9, y), style: _leafStyle),
    ]);
  }
  const scale = ScaleSpec(domains: [0, 1], nice: false);
  return textChart([
    LinkMark<double>(
      dataProvider: ConstDataProvider([0.4615, 0.5195]),
      encoders: [
        Encoder.of(dim: Dim.x, accessor: (x, _) => x, scale: scale),
        Encoder.valueOf(dim: Dim.y, value: const [16 / 600, 584 / 600], scale: scale),
        Encoder.valueOf(
          dim: Dim.style,
          value: const PaintStyle.stroke(strokeColor: Color(0xCC000000), strokeWidth: 2),
        ),
      ],
    ),
    positionedText(
      ConstDataProvider(labels),
      text: (label, _) => label.text,
      position: (label, _) => label.position,
      style: (label, _) => label.style,
    ),
  ]);
}

final _stemLeafChart = _build();
