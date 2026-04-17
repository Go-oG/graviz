import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart' hide Align, Animation, Tooltip;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final pointRangeExample = _pointRange();

ExampleItem _pointRange() {
  final data = AssetDataProvider(
    asset: 'assets/data/antv/top-30-countries-by-quality-of-life.json',
  );

  return ExampleItem(
    '区域标记的散点图',
    'assets/previews/annotations/range/point_range.png',
    sourceCode: exampleSources['annotations/range/point_range.dart']!,
    option: ChartOption(
      coord: [
        Cartesian(
          axisStyles: const [
            AxisSpec.ofX(enable: false),
            AxisSpec.ofY(enable: false),
          ],
        ),
      ],
      marks: [
        RangeMark<Map<String, Object?>>(
          id: 'quadrants',
          encoders: [
            xField(
              'x',
              independent: true,
              scale: const ScaleSpec(domains: [0, 1]),
            ),
            yField(
              'y',
              independent: true,
              scale: const ScaleSpec(domains: [0, 1]),
            ),
            Encoder.valueOf(
              dim: Dim.style,
              value: const PaintStyle(
                fillColor: Color(0x265b8ff9),
                strokeColor: Color(0xff5b8ff9),
              ),
            ),
          ],
          dataProvider: ConstDataProvider([
            {
              'x': [0, 0.5],
              'y': [0, 0.5],
            },
            {
              'x': [0.5, 1],
              'y': [0.5, 1],
            },
          ]),
        ),
        PointMark<Map<String, Object?>>(
          id: 'countries',
          label: DataLabel(
            text: (e) => LabelFormatters.ofDim(e, Dim.label),
            position: (_) => LabelPosition.bottom,
            offset: (_) => const Offset(0, 3),
            style: (_) => const LabelStyle(
              textStyle: TextStyle(fontSize: 10, color: Color(0xff1d2129)),
            ),
          ),
          encoders: [
            xField(
              'x',
              scale: const ScaleSpec(domains: [137.5, 212], nice: false),
            ),
            yField('y', scale: const ScaleSpec(domains: [0, 80], nice: false)),
            Encoder.valueOf(dim: Dim.shape, value: ShapeSpec.circle),
            Encoder.of(dim: Dim.label, accessor: (e, _) => e['name']),
            Encoder.valueOf(dim: Dim.width, value: 7),
            Encoder.valueOf(dim: Dim.height, value: 7),
            Encoder.valueOf(
              dim: Dim.style,
              value: const PaintStyle(
                fillColor: Color(0xff5b8ff9),
                strokeColor: Color(0xff5b8ff9),
                strokeWidth: 2,
              ),
            ),
          ],
          dataProvider: data,
        ),
      ],
    ),
  );
}
