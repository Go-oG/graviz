import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../data/radars_data.dart';

const radarGridStroke = PaintStyle.stroke(strokeColor: Color(0xFFE2E3E5));
const radarGridLines = SplitLine(s1: radarGridStroke, s2: radarGridStroke);
const radarAxisStroke = PaintStyle.stroke(strokeColor: Color(0xFFB8BABB), strokeWidth: 0.8);
const radarAxisText = LabelStyle(
  textStyle: TextStyle(color: Color(0xFF97999C), fontSize: 14, fontFamily: 'NotoSansSC'),
);
const radarShadedBand = PaintStyle.fill(fillColor: Color(0x0A000000));

ScaleSpec radarCategories(List<String> categories) =>
    ScaleSpec(domains: categories, bandAxisMode: BandMode.bb, innerPadding: 0);

// 等分整圆，最后一根轴留出到起点的间隔
ScaleSpec metricRadarCategories(List<String> categories) => ScaleSpec(
  domains: categories,
  ranges: [0, (categories.length - 1) / categories.length],
  bandAxisMode: BandMode.bb,
  innerPadding: 0,
);

enum RadarScoreStyle { filled, grid, background }

ChartOption buildRadarScoreChart(RadarScoreStyle kind) {
  final filled = kind == RadarScoreStyle.filled;
  final grid = kind == RadarScoreStyle.grid;
  final data = ConstDataProvider(RadarsData.radarScores);
  final scores = ScaleSpec(domains: [0, filled ? 70 : 80], splitCount: filled ? 7 : 4, nice: false);
  final labelStyle = filled
      ? radarAxisText.copyWith(
          textStyle: radarAxisText.textStyle.copyWith(color: const Color(0xFF292D31), fontSize: 12),
        )
      : radarAxisText;
  final dimensions = [
    Encoder<Map<String, Object>>.of(
      dim: Dim.x,
      fieldName: 'item',
      accessor: (row, _) => row['item'],
      scale: radarCategories(_items),
    ),
    Encoder<Map<String, Object>>.of(dim: Dim.series, accessor: (row, _) => row['type']),
  ];
  final score = Encoder<Map<String, Object>>.of(
    dim: Dim.y,
    fieldName: 'score',
    accessor: (row, _) => row['score'],
    scale: scores,
  );
  Color color(Map<String, Object> row) {
    final first = row['type'] == 'a';
    if (filled) return first ? const Color(0xFF5B8FF9) : const Color(0xFF4FD4A5);
    return first ? const Color(0xFF2881DB) : const Color(0xFF23BEC1);
  }

  return ChartOption(
    marks: [
      if (filled || grid)
        AreaMark<Map<String, Object>>(
          encoders: [
            ...dimensions,
            Encoder.of(dim: Dim.y, accessor: (row, _) => [0, row['score']], scale: scores),
            Encoder.of(dim: Dim.style, accessor: (row, _) => color(row).withValues(alpha: 0.5)),
          ],
          dataProvider: data,
        ),
      LineMark<Map<String, Object>>(
        encoders: [
          ...dimensions,
          score,
          Encoder.of(
            dim: Dim.style,
            accessor: (row, _) => PaintStyle.stroke(strokeColor: color(row), strokeWidth: grid ? 2.4 : 2),
          ),
        ],
        dataProvider: data,
      ),
      if (!filled)
        PointMark<Map<String, Object>>(
          encoders: [
            ...dimensions,
            score,
            Encoder.of(dim: Dim.style, accessor: (row, _) => color(row)),
            Encoder.valueOf(dim: Dim.width, value: 7),
            Encoder.valueOf(dim: Dim.height, value: 7),
          ],
          dataProvider: data,
        ),
    ],
    coord: [
      Polar(
        centerX: Num.percent(filled ? 0.503 : 0.48),
        centerY: Num.percent(filled || grid ? 0.51 : 0.505),
        outerRadius: Num.percent(filled ? 0.86 : (grid ? 0.925 : 0.9)),
        padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 16),
        splitUseLine: grid,
        axisStyles: [
          AxisSpec.ofX(
            label: AxisLabel(inside: false, padding: filled ? 4 : 5, style: labelStyle),
            tick: null,
            splitLine: radarGridLines,
          ),
          AxisSpec.ofY(
            label: AxisLabel(inside: true, padding: 3, style: labelStyle),
            tick: null,
            splitLine: radarGridLines,
            splitArea: kind == RadarScoreStyle.background
                ? const SplitArea(s1: PaintStyle.empty, s2: radarShadedBand)
                : null,
          ),
        ],
      ),
    ],
    interactions: switch (kind) {
      RadarScoreStyle.filled => null,
      RadarScoreStyle.grid => [ElementHighlight(), TooltipInteraction(shared: false)],
      RadarScoreStyle.background => [
        TooltipInteraction(
          shared: true,
          crosshairs: true,
          indicators: const [
            Indicator(axisDim: AxisDim.x, dash: [4, 4]),
            Indicator(axisDim: AxisDim.y, dash: [4, 4]),
          ],
        ),
      ],
    },
  );
}

const _items = [
  'Design',
  'Development',
  'Marketing',
  'Users',
  'Test',
  'Language',
  'Technology',
  'Support',
  'Sales',
  'UX',
];
