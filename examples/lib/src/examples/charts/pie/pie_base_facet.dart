import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final pieBaseFacetExample = ExampleItem(
  '2018 年第一季度短视频用户性别分布',
  'assets/previews/charts/pie/pie_base_facet.png',
  sourceCode: exampleSources['charts/pie/pie_base_facet.dart']!,
  option: _buildFacetDonuts(),
);

const _facets = [
  (id: 'male', label: '男性', value: 56.4, color: Color(0xff489cf6)),
  (id: 'female', label: '女性', value: 43.6, color: Color(0xffe07484)),
];

ChartOption _buildFacetDonuts() {
  return ChartOption(
    coord: [
      for (final facet in _facets)
        Theta(
          id: facet.id,
          outerRadius: const Num.percent(0.77),
          innerRadius: const Num.percent(0.48),
          axisStyles: pieAxes,
        ),
    ],
    composition: SpaceLayer(
      children: [
        LayerItem(
          child: SpaceFlex(children: [for (final facet in _facets) FlexItem(composition: CoordComposition(facet.id))]),
        ),
      ],
    ),
    marks: [
      for (final facet in _facets)
        IntervalMark<(num, Color)>(
          coordId: facet.id,
          encoders: [
            Encoder.of(dim: Dim.y, accessor: (row, _) => row.$1, scale: pieValueScale),
            Encoder.of(dim: Dim.style, accessor: (row, _) => row.$2),
          ],
          dataProvider: ConstDataProvider([(facet.value, facet.color), (100 - facet.value, const Color(0xffe9e9e9))]),
          transforms: const [pieStack],
        ),
      for (final facet in _facets) ...[
        pieCenterText(facet.label, x: 0.5, dy: -12, size: 16, weight: FontWeight.bold, coordId: facet.id),
        pieCenterText(facet.value.toString(), x: 0.5, dy: 18, size: 24, weight: FontWeight.bold, coordId: facet.id),
      ],
    ],
  );
}
