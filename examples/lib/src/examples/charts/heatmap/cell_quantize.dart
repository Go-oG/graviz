import 'dart:ui';

import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final cellQuantizeExample = ExampleItem(
  "量化热力图",
  'assets/previews/charts/heatmap/cell_quantize.jpg',
  sourceCode: exampleSources['charts/heatmap/cell_quantize.dart']!,
  option: ChartOption(
    marks: [
      CellMark<Map<String, Object?>>(
        expectedStyleType: StyleType.both,
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (datum, index) => (index ~/ 5) + 1),
          Encoder.of(dim: Dim.y, accessor: (datum, index) => (index % 5) + 1),
          Encoder.of(
            dim: Dim.style,
            accessor: (datum, _) {
              final salary = datum['salary'] as num;
              if (salary >= 200384.67) return '2';
              if (salary >= 100192.33) return '1';
              return '0';
            },
            scale: ScaleSpec(
              type: ScaleType.ordinal,
              domains: ['0', '1', '2'],
              ranges: [
                PaintStyle(
                  fillColor: const Color(0xffeeeeee),
                  strokeColor: const Color(0xff000000),
                ),
                PaintStyle(
                  fillColor: const Color(0xffffc3ce),
                  strokeColor: const Color(0xff000000),
                ),
                PaintStyle(
                  fillColor: const Color(0xffff0d0d),
                  strokeColor: const Color(0xff000000),
                ),
              ],
            ),
          ),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/89c20fe8-0c6f-46c8-b36b-4cb653dba8ed.json',
          arrayItemKey: 'salary',
        ),
        shapeBuilder: (v, t, desc) async =>
            RectShape.fromRect(desc.boundary.asRect.deflate(2)),
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
  ),
);
