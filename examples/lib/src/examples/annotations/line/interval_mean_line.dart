import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart' hide Animation, Tooltip;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final intervalMeanLineExample = _intervalMeanLine();

ExampleItem _intervalMeanLine() {
  final data = AssetDataProvider(asset: 'assets/data/antv/seattle-weather.json');
  return ExampleItem(
    '平均值线标注的柱状图',
    'assets/previews/annotations/line/interval_mean_line.png',
    sourceCode: exampleSources['annotations/line/interval_mean_line.dart']!,
    option: ChartOption(
      marks: [
        IntervalMark<Map<String, Object?>>(
          id: 'monthly-precipitation',
          encoders: [
            Encoder.of(
              dim: Dim.x,
              fieldName: 'month',
              accessor: (e, _) => DateTime.parse(e['date'] as String).toUtc().month - 1,
              scale: const ScaleSpec(
                type: ScaleType.band,
                domains: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11],
              ),
            ),
            yField(
              'precipitation',
              scale: const ScaleSpec(domains: [0, 6], splitCount: 5, nice: false),
            ),
            Encoder.valueOf(
              dim: Dim.style,
              value: const PaintStyle.fill(fillColor: Color(0xff5b8ff9)),
            ),
          ],
          dataProvider: data,
          transforms: [
            GroupXTransform(
              reducers: [ReducerItem(resultDim: Dim.y, valueDim: Dim.y, reducer: Reducers.mean)],
            ),
          ],
          tooltip: Tooltip(
            item: CallbackTooltipItemSpec((context, view, element, tooltip) {
              final node = element as LeafElement;
              final value = node.datum.rowDimData(Dim.y) as num;
              return TooltipItem(
                title: 'precipitation',
                desc: value.toStringAsFixed(2),
                value: value,
                element: node,
                markIndex: node.datum.markIndex,
                shape: node.generateShapeType(),
                style: node.style,
                titleStyle: tooltip.getTitleStyle(context),
                descStyle: tooltip.getItemDescStyle(context),
              );
            }),
          ),
        ),
        LineYMark<Map<String, Object?>>(
          id: 'mean-precipitation',
          shapeBuilder: shared.referenceLineShape,
          encoders: [
            yField('precipitation'),
            Encoder.valueOf(dim: Dim.style, value: shared.annotationStyle),
          ],
          dataProvider: data,
          transforms: [
            GroupXTransform(
              reducers: [ReducerItem(resultDim: Dim.y, valueDim: Dim.y, reducer: Reducers.mean)],
            ),
          ],
          dash: const [3, 3],
        ),
      ],
      interactions: [ElementHighlight(), TooltipInteraction()],
    ),
  );
}
