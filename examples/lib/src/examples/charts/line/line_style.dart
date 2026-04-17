import 'dart:ui';

import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final lineStyleExample = ExampleItem(
  '折线标记样式',
  'assets/previews/charts/line/line_style.png',
  sourceCode: exampleSources['charts/line/line_style.dart']!,
  option: _buildLineStyle(),
);

ChartOption _buildLineStyle() {
  final provider = AssetDataProvider(asset: 'assets/data/antv/doughnut-purchases.json');
  const years = ['1996', '1998', '2000', '2002', '2004', '2006', '2008', '2010', '2012', '2014'];
  const yearScale = ScaleSpec(type: ScaleType.band, domains: years);
  final x = xField<Map<String, Object?>>('year', scale: yearScale);
  const countScale = ScaleSpec(domains: [0, 10000], interval: 2000);
  final y = Encoder<Map<String, Object?>>.of(
    dim: Dim.y,
    accessor: (row, _) => row['year'] == '2004' ? null : row['count'],
    scale: countScale,
  );
  const curve = MonotoneXCurve(smooth: 0.5);
  return ChartOption(
    padding: linePadding,
    theme: lineTheme,
    legend: Legend(
      maxWidth: null,
      margin: const EdgeInsets.only(bottom: 12),
      icon: ShapeSpec.rect,
      itemBuilder: DefaultLegendItemBuilder(
        iconSize: const Size(8, 2),
        iconStyle: (key, _) => PaintStyle.fill(fillColor: linePalette[years.indexOf(key.value as String)]),
      ),
    ),
    coord: [lineAxes('year', 'count')],
    marks: [
      LinkMark<Map<String, Object?>>(
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (row, _) => [row['from'], row['to']], scale: yearScale),
          Encoder.of(dim: Dim.y, accessor: (row, _) => row['count'], scale: countScale),
          Encoder.valueOf(dim: Dim.style, value: const Color(0xFFB8BEC3)),
        ],
        dash: const [3, 3],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/antv/doughnut-purchases.json',
          transform: [
            LineDataTransform((rows) {
              final missing = rows.indexWhere((row) => row['year'] == '2004');
              final before = rows[missing - 1];
              final after = rows[missing + 1];
              return [
                {
                  'from': before['year'],
                  'to': after['year'],
                  'count': [before['count'], after['count']],
                },
              ];
            }),
          ],
        ),
      ),
      LineMark<Map<String, Object?>>(
        lineStyle: curve,
        encoders: [
          x,
          y,
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(strokeWidth: 9, strokeColor: Color(0xFFE4E6E8), strokeCap: StrokeCap.round),
          ),
        ],
        dataProvider: provider,
      ),
      LineMark<Map<String, Object?>>(
        lineStyle: curve,
        encoders: [
          x,
          y,
          Encoder.of(dim: Dim.style, accessor: (row, _) => linePalette[years.indexOf(row['year'] as String)]),
          Encoder.valueOf(dim: Dim.series, value: lineBlue),
          Encoder.valueOf(dim: Dim.width, value: 3),
        ],
        dataProvider: provider,
      ),
      PointMark<Map<String, Object?>>(
        encoders: [
          x,
          y,
          seriesField('year'),
          Encoder.valueOf(dim: Dim.style, value: PaintStyle.empty),
        ],
        dataProvider: provider,
        label: DataLabel.of(dim: Dim.y, formater: (value) => value.toString(), position: (_) => LabelPosition.topRight),
      ),
    ],
  );
}
