import 'dart:ui';

import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../annotations/line/shared.dart' as line;
import '../../source_code.g.dart';

final cellHeatmapExample = ExampleItem(
  "热力图",
  'assets/previews/charts/heatmap/cell_heatmap.jpg',
  sourceCode: exampleSources['charts/heatmap/cell_heatmap.dart']!,
  option: _buildHeatmap(),
);

ChartOption _buildHeatmap() {
  return ChartOption(
    coord: [
      Cartesian(axisStyles: [AxisSpec.ofX(enable: false)]),
    ],
    marks: [
      CellMark<Map<String, Object?>>(
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (e, _) => (e)['year']),
          Encoder.of(dim: Dim.y, accessor: (e, _) => (e)['name']),
          Encoder.of(
            dim: Dim.style,
            accessor: (e, _) {
              final value = e['value'];
              if (value == null) {
                return const Color(0xffeeeeee);
              }
              final number = (value as num).toDouble();
              if (number == 0) {
                return const Color(0xffffffff);
              }
              return Palette.interpolatePuRd((number / 3000).clamp(0, 1));
            },
          ),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/antv/vaccines.json',
        ),
        shapeBuilder: (v, t, desc) async =>
            RectShape.fromRect(desc.boundary.asRect.deflate(0.5)),
      ),
      LineXMark(
        shapeBuilder: line.referenceLineShape,
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (e, _) => 1963),
          Encoder.valueOf(
            value: const PaintStyle.stroke(strokeColor: Color(0xff222222)),
            dim: Dim.style,
          ),
        ],
        dataProvider: ConstDataProvider([1963]),
      ),
    ],
  );
}
