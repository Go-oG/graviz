import 'dart:ui';

import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final cellQuantileExample = ExampleItem(
  "分位数热力图",
  'assets/previews/charts/heatmap/cell_quantile.jpg',
  sourceCode: exampleSources['charts/heatmap/cell_quantile.dart']!,
  option: _buildQuantileHeatmap(),
);

ChartOption _buildQuantileHeatmap() {
  return ChartOption(
    marks: [
      CellMark<Map<String, Object?>>(
        expectedStyleType: StyleType.both,
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (e, i) => (i ~/ 5) + 1),
          Encoder.of(dim: Dim.y, accessor: (e, i) => (i % 5) + 1),
          Encoder.of(
            dim: Dim.style,
            accessor: (e, _) {
              final salary = e['salary'] as num;
              if (salary >= 55001) return '2';
              if (salary > 25654) return '1';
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
    coord: [Cartesian()],
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
  );
}
