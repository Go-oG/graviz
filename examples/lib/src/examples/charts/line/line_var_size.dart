import 'dart:ui';

import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final lineVarSizeExample = ExampleItem(
  '变宽折线图',
  'assets/previews/charts/line/line_var_size.png',
  sourceCode: exampleSources['charts/line/line_var_size.dart']!,
  option: ChartOption(
    padding: linePadding,
    theme: lineTheme,
    legend: Legend(
      maxWidth: null,
      margin: const EdgeInsets.only(bottom: 12),
      icon: ShapeSpec.rect,
      itemBuilder: DefaultLegendItemBuilder(
        iconSize: const Size(8, 2),
        iconStyle: (key, _) => PaintStyle.fill(fillColor: linePalette[_symbols.indexOf(key.value as String)]),
      ),
    ),
    coord: [lineAxes(null, 'price', xFormat: calendarYear, xGrid: true)],
    marks: [
      LineMark<Map<String, Object?>>(
        clip: false,
        encoders: [
          calendarX(symbolDate, months: 24),
          yField(
            'price',
            scale: const ScaleSpec(domains: [5, 720], nice: false, tickMethod: LineIntervalTicks(100)),
          ),
          seriesField('symbol'),
          Encoder.of(
            dim: Dim.style,
            accessor: (row, _) => PaintStyle.stroke(
              strokeColor: linePalette[_symbols.indexOf(row['symbol'] as String)],
              strokeWidth: 0.7 + 7 * (row['price'] as num) / 707,
              strokeCap: StrokeCap.round,
              strokeJoin: StrokeJoin.round,
            ),
          ),
        ],
        dataProvider: AssetDataProvider(asset: symbolAsset),
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
  ),
);

const _symbols = ['MSFT', 'AMZN', 'IBM', 'GOOG', 'AAPL'];
