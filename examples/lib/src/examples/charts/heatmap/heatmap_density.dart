import 'dart:ui';

import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart' show EdgeInsets, TextStyle;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'heatmap_layer.dart';

final heatmapDensityExample = ExampleItem(
  '散点分布热力',
  'assets/previews/charts/heatmap/heatmap_density.jpg',
  sourceCode: exampleSources['charts/heatmap/heatmap_density.dart']!,
  option: _buildDensityChart(),
);

ChartOption _buildDensityChart() {
  const xMin = -0.5, xMax = 4.0, yMin = -2000, yMax = 20000;
  const xScale = ScaleSpec(domains: [xMin, xMax], start0: false, nice: false, splitCount: 9);
  const yScale = ScaleSpec(domains: [yMin, yMax], start0: false, nice: false, splitCount: 11);
  final diamonds = AssetDataProvider(asset: 'assets/data/antv/diamond.json');
  final densitySamples = TransformDataProvider(
    source: diamonds,
    converter: (rows) => [
      for (final row in rows)
        {
          'x': ((row['carat'] as num) - xMin) / (xMax - xMin) * 1.5,
          'y': ((row['price'] as num) - yMin) / (yMax - yMin),
        },
    ],
  );
  const gridStyle = PaintStyle.stroke(strokeColor: Color(0xFFE9EBEF), strokeWidth: 0.5);
  const gridLines = SplitLine(s1: gridStyle, s2: gridStyle);
  const axisLabel = AxisLabel(
    style: LabelStyle(
      textStyle: TextStyle(fontFamily: 'NotoSansSC', color: Color(0xFF777D85), fontSize: 11),
    ),
    showMinLabel: true,
    showMaxLabel: true,
  );

  return ChartOption(
    padding: const EdgeInsets.fromLTRB(16, 16, 24, 12),
    legend: const Legend(show: false),
    coord: [
      Cartesian(
        axisStyles: [
          const AxisSpec.ofX(
            title: AxisTitle(
              'carat',
              align: Align.center,
              labelStyle: LabelStyle(
                textStyle: TextStyle(
                  fontFamily: 'NotoSansSC',
                  color: Color(0xFF343A43),
                  fontSize: 13,
                ),
              ),
            ),
            label: axisLabel,
            splitLine: gridLines,
          ),
          AxisSpec.ofY(
            label: axisLabel.copyWith(formatter: (price) => '${(price as num).round()}'),
            splitLine: gridLines,
          ),
        ],
      ),
    ],
    marks: [
      heatmapLayer(
        source: densitySamples,
        axes: (x: xScale, y: yScale),
        density: const KdeDensityTransform(
          fields: ['x', 'y'],
          extent: [
            [0, 1.5],
            [0, 1],
          ],
          steps: heatmapResolution,
          bandwidth: 0.05,
        ),
        opacity: 0.48,
        peakFraction: 0.62,
      ),
      PointMark<Map<String, Object?>>(
        dataProvider: diamonds,
        encoders: [
          Encoder.of(
            dim: Dim.x,
            fieldName: 'carat',
            accessor: (row, _) => row['carat'],
            scale: xScale,
          ),
          Encoder.of(
            dim: Dim.y,
            fieldName: 'price',
            accessor: (row, _) => row['price'],
            scale: yScale,
          ),
          Encoder.valueOf(dim: Dim.width, value: 6.0),
          Encoder.valueOf(
            dim: Dim.style,
            value: PaintStyle.stroke(strokeColor: Color(0xD94C82DB), strokeWidth: 0.9),
          ),
        ],
        expectedStyleType: StyleType.side,
      ),
    ],
    interactions: [TooltipInteraction(filter: (item) => item.mark is PointMark)],
  );
}
