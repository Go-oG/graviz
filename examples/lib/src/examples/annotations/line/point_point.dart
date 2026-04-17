import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart' hide Animation, Tooltip;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final pointPointExample = _pointPoint();

ExampleItem _pointPoint() {
  final data = AssetDataProvider(
    asset: 'assets/data/antv/penguins.json',
    transform: [
      MapTransform((e) {
        final value = e['body_mass_g'];
        return {...e, 'body_mass_g': value is num ? value : num.tryParse('$value')};
      }),
      FilterTransform((e) => e['body_mass_g'] != null && e['species'] != null),
    ],
  );

  List<Encoder<Map<String, Object?>>> encoders() => [
    Encoder.of(dim: Dim.x, accessor: (e, _) => e['body_mass_g']),
    Encoder.of(dim: Dim.y, accessor: (e, _) => e['species']),
  ];

  return ExampleItem(
    '点标记的散点图',
    'assets/previews/annotations/line/point_point.jpg',
    sourceCode: exampleSources['annotations/line/point_point.dart']!,
    option: ChartOption(
      marks: [
        LinkMark<Map<String, Object?>>(
          encoders: [
            ...encoders(),
            Encoder.valueOf(
              dim: Dim.style,
              value: const PaintStyle.stroke(strokeColor: Colors.black),
            ),
          ],
          dataProvider: data,
          transforms: [
            GroupYTransform(
              reducers: [
                ReducerItem(resultDim: Dim.x, valueDim: Dim.x, reducer: Reducers.min),
                ReducerItem(resultDim: Dim.x1, valueDim: Dim.x, reducer: Reducers.max),
              ],
            ),
          ],
        ),
        PointMark<Map<String, Object?>>(
          encoders: [
            ...encoders(),
            Encoder.valueOf(dim: Dim.width, value: 5),
            Encoder.valueOf(dim: Dim.height, value: 5),
          ],
          dataProvider: data,
        ),
        PointMark<Map<String, Object?>>(
          encoders: [
            ...encoders(),
            Encoder.valueOf(dim: Dim.shape, value: ShapeSpec.rect),
            Encoder.valueOf(dim: Dim.width, value: 3),
            Encoder.valueOf(dim: Dim.height, value: 12),
            Encoder.valueOf(
              dim: Dim.style,
              value: const PaintStyle.fill(fillColor: Colors.red),
            ),
          ],
          dataProvider: data,
          transforms: [
            GroupYTransform(
              reducers: [ReducerItem(resultDim: Dim.x, valueDim: Dim.x, reducer: Reducers.median)],
            ),
          ],
        ),
      ],
    ),
  );
}
