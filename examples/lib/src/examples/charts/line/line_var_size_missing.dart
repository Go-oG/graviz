import 'dart:ui';

import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart' show LinearGradient;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final lineVarSizeMissingExample = ExampleItem(
  '缺失变宽折线图',
  'assets/previews/charts/line/line_var_size_missing.png',
  sourceCode: exampleSources['charts/line/line_var_size_missing.dart']!,
  option: ChartOption(
    padding: linePadding,
    theme: lineTheme,
    legend: lineColorLegend(
      'close',
      range: const LegendRange(min: 93, max: 146, gradient: LinearGradient(colors: [Color(0xFFE6F1FF), lineBlue])),
    ),
    coord: [lineAxes(null, 'close1', xFormat: calendarMonth, xGrid: true)],
    marks: [
      LineMark<Map<String, Object?>>(
        encoders: [
          calendarX(stockDate, months: 1),
          Encoder.of(
            dim: Dim.y,
            fieldName: 'close1',
            accessor: (row, _) => _isGap(stockDate(row)) ? null : row['close'],
            scale: const ScaleSpec(domains: [93, 147], nice: false, tickMethod: LineIntervalTicks(10)),
          ),
          Encoder.valueOf(dim: Dim.series, value: 'close'),
          Encoder.of(
            dim: Dim.style,
            accessor: (row, _) {
              final price = row['close'] as num;
              return PaintStyle.stroke(
                strokeColor: lineBlue,
                strokeWidth: 0.8 + 7 * ((price - 93) / 53).clamp(0.0, 1.0),
                strokeCap: StrokeCap.round,
                strokeJoin: StrokeJoin.round,
              );
            },
          ),
        ],
        dataProvider: AssetDataProvider(
          asset: stockAsset,
          transform: [FilterTransform<Map<String, Object?>>((row) => stockDate(row).isBefore(DateTime(2007, 9, 13)))],
        ),
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
  ),
);

bool _isGap(DateTime date) => switch (date.month) {
  5 => date.day < 7,
  6 || 8 => date.day < 7,
  7 => date.day < 9,
  9 => date.day < 6,
  _ => false,
};
