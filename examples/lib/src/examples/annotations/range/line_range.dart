import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart' hide Align, Animation, Tooltip;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final lineRangeExample = _lineRange();

ExampleItem _lineRange() {
  final data = AssetDataProvider(asset: 'assets/data/antv/year-population.json');

  return ExampleItem(
    '区间标准的折线图',
    'assets/previews/annotations/range/line_range.png',
    sourceCode: exampleSources['annotations/range/line_range.dart']!,
    option: ChartOption(
      coord: [
        Cartesian(
          axisStyles: const [
            AxisSpec.ofX(title: AxisTitle('year', align: Align.center)),
            AxisSpec.ofY(title: AxisTitle.ofY('population')),
          ],
        ),
      ],
      legend: const Legend(icon: ShapeSpec.rect),
      marks: [
        RangeMark<Map<String, Object?>>(
          id: 'eras',
          extendY: true,
          encoders: [
            Encoder.of(dim: Dim.x, accessor: (e, _) => e['year']),
            Encoder.of(
              dim: Dim.style,
              accessor: (e, _) => e['event'],
              scale: const ScaleSpec(ranges: [Color(0xfffaad14), Color(0xff30bf78)]),
            ),
            Encoder.valueOf(dim: Dim.opacity, value: 0.75),
          ],
          dataProvider: ConstDataProvider([
            {
              'year': [DateTime.utc(1933), DateTime.utc(1945)],
              'event': 'Nazi Rule',
            },
            {
              'year': [DateTime.utc(1948), DateTime.utc(1989)],
              'event': 'GDR (East Germany)',
            },
          ]),
        ),
        LineMark<Map<String, Object?>>(
          id: 'population-line',
          encoders: [
            Encoder.of(dim: Dim.x, accessor: (e, _) => _yearOf(e['year'])),
            Encoder.of(dim: Dim.y, accessor: (e, _) => e['population']),
            Encoder.valueOf(
              dim: Dim.style,
              value: const PaintStyle.stroke(strokeColor: Color(0xff333333)),
            ),
          ],
          dataProvider: data,
        ),
        PointMark<Map<String, Object?>>(
          id: 'population-points',
          encoders: [
            Encoder.of(dim: Dim.x, accessor: (e, _) => _yearOf(e['year'])),
            Encoder.of(dim: Dim.y, accessor: (e, _) => e['population']),
            Encoder.valueOf(dim: Dim.width, value: 5),
            Encoder.valueOf(dim: Dim.height, value: 5),
            Encoder.valueOf(
              dim: Dim.style,
              value: const PaintStyle(
                fillColor: Color(0xff333333),
                strokeColor: Colors.white,
                strokeWidth: 1.5,
              ),
            ),
          ],
          dataProvider: data,
        ),
      ],
    ),
  );
}

DateTime _yearOf(Object? value) {
  if (value is num) {
    return DateTime.utc(value.toInt());
  }
  final text = '$value';
  return DateTime.tryParse(text) ?? DateTime.utc(int.parse(text));
}
