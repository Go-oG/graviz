import 'dart:ui';

import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

const _bounds = Rect.fromLTWH(0, 0, 800, 600);

final voronoiExample = ExampleItem(
  '沃罗诺伊图',
  'assets/previews/charts/voronoi/voronoi.jpg',
  sourceCode: exampleSources['charts/voronoi/voronoi.dart']!,
  option: ChartOption(
    padding: const EdgeInsets.fromLTRB(19, 17, 17, 14),
    legend: const Legend(show: false),
    marks: [
      AggregateMark<Map<String, Object?>>(
        datas: AssetDataProvider(asset: 'assets/data/alipay/voronoi.json'),
        layout: DelaunayLayout(
          triangle: false,
          voronoiBounds: _bounds,
          xFun: (site) => (site['x'] as num).toDouble(),
          yFun: (site) => _bounds.height - (site['y'] as num),
        ),
        idFun: (sites) => '${sites.first['x']},${sites.first['y']}',
        expectedStyleType: StyleType.both,
        encoders: [
          Encoder.of(
            dim: Dim.style,
            accessor: (cell, _) => PaintStyle(
              fillColor: Color.lerp(
                const Color(0xFF95B6FA),
                const Color(0xFFFFEBF4),
                (cell.values.first.value['value'] as num) / 99,
              ),
              strokeColor: const Color(0xFFFFFFFF),
              strokeWidth: 1.5,
            ),
          ),
          Encoder.of(dim: Dim.label, fieldName: '数值', accessor: (cell, _) => cell.values.first.value['value']),
        ],
        tooltip: const Tooltip(
          item: FieldTooltipItemSpec(titleDim: Dim.label, valueDim: Dim.label),
        ),
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
  ),
);
