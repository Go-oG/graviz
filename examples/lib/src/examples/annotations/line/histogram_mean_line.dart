import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart' hide Animation, Tooltip;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final histogramMeanLineExample = _histogramMeanLine();

ExampleItem _histogramMeanLine() {
  final data = AssetDataProvider(
    asset: 'assets/data/antv/movies.json',
    transform: [FilterTransform((e) => (e['IMDB Rating'] as num? ?? 0) > 0)],
  );
  return ExampleItem(
    '平均值线标注的直方图',
    'assets/previews/annotations/line/histogram_mean_line.png',
    sourceCode: exampleSources['annotations/line/histogram_mean_line.dart']!,
    option: ChartOption(
      marks: [
        IntervalMark<Map<String, Object?>>(
          id: 'rating-histogram',
          encoders: [
            xField('IMDB Rating', scale: const ScaleSpec(start0: false)),
            Encoder.valueOf(
              dim: Dim.y,
              fieldName: 'count',
              value: 1,
              scale: const ScaleSpec(domains: [0, 1000], nice: false),
            ),
            Encoder.valueOf(
              dim: Dim.style,
              value: const PaintStyle.fill(fillColor: Color(0xff5b8ff9)),
            ),
          ],
          dataProvider: data,
          transforms: [
            BinXTransform(thresholds: 9, reducers: {Dim.y: Reducers.count}),
          ],
          shapeBuilder: (_, _, desc) => RectShape.fromRect(desc.boundary.asRect.deflate(1)),
        ),
        LineXMark<Map<String, Object?>>(
          id: 'mean-rating',
          shapeBuilder: shared.referenceLineShape,
          encoders: [
            xField('IMDB Rating'),
            Encoder.valueOf(dim: Dim.style, value: shared.annotationStyle),
          ],
          dataProvider: data,
          transforms: [
            GroupColorTransform(
              reducers: [ReducerItem(resultDim: Dim.x, valueDim: Dim.x, reducer: Reducers.mean)],
            ),
          ],
          dash: const [4, 4],
        ),
      ],
    ),
  );
}
