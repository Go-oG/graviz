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
    xOf((e) => e['body_mass_g']),
    yOf((e) => e['species']),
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
            styleValue(const PaintStyle.stroke(strokeColor: Colors.black)),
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
            ...sizeValue(5),
          ],
          dataProvider: data,
        ),
        PointMark<Map<String, Object?>>(
          encoders: [
            ...encoders(),
            shapeValue(ShapeSpec.rect),
            widthValue(3),
            heightValue(12),
            colorValue(Colors.red),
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
