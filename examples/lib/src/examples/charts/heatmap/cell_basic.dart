import 'dart:ui';

import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final cellBasicExample = ExampleItem(
  "华夫饼图",
  'assets/previews/charts/heatmap/cell_basic.png',
  sourceCode: exampleSources['charts/heatmap/cell_basic.dart']!,
  option: _buildWaffleChart(),
);

ChartOption _buildWaffleChart() {
  return ChartOption(
    legend: const Legend(position: Position.top, align: Align.start),
    coord: [
      Cartesian(
        axisStyles: [
          AxisSpec.ofX(title: const AxisTitle('x')),
          AxisSpec.ofY(title: const AxisTitle.ofY('y')),
        ],
      ),
    ],
    marks: [
      CellMark<Map<String, Object?>>(
        expectedStyleType: StyleType.both,
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (e, _) => (e)['x']),
          Encoder.of(dim: Dim.y, accessor: (e, _) => (e)['y']),
          Encoder.of(
            dim: Dim.style,
            accessor: (e, _) => (e['index'] as int).toString(),
            scale: ScaleSpec(
              type: ScaleType.ordinal,
              ranges: [
                PaintStyle(
                  fillColor: const Color(0xff0d89fa),
                  strokeColor: const Color(0xff333333),
                ),
                PaintStyle(
                  fillColor: const Color(0xff0dcccb),
                  strokeColor: const Color(0xff333333),
                ),
                PaintStyle(
                  fillColor: const Color(0xfff88e5d),
                  strokeColor: const Color(0xff333333),
                ),
                PaintStyle(
                  fillColor: const Color(0xffdb88fb),
                  strokeColor: const Color(0xff333333),
                ),
                PaintStyle(
                  fillColor: const Color(0xff7d6cfa),
                  strokeColor: const Color(0xff333333),
                ),
                PaintStyle(
                  fillColor: const Color(0xff59c747),
                  strokeColor: const Color(0xff333333),
                ),
                PaintStyle(
                  fillColor: const Color(0xffc5953d),
                  strokeColor: const Color(0xff333333),
                ),
                PaintStyle(
                  fillColor: const Color(0xffff87cc),
                  strokeColor: const Color(0xff333333),
                ),
                PaintStyle(
                  fillColor: const Color(0xff0d97b5),
                  strokeColor: const Color(0xff333333),
                ),
              ],
            ),
          ),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/bd287f2c-3e2b-4d0a-8428-6a85211dce33.json',
        ),
        shapeBuilder: (v, t, desc) async {
          return RectShape.fromRect(desc.boundary.asRect.deflate(2));
        },
      ),
    ],
  );
}
