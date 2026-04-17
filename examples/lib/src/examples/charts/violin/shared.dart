import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../box/shared.dart' as box;
import '../rose/shared.dart' show DashedGridPolar;

const _measurements = ['PetalWidth', 'PetalLength', 'SepalWidth', 'SepalLength'];
const _species = ['I. setosa', 'I. versicolor', 'I. virginica'];
const _colors = [Color(0xFF398AFF), Color(0xFF37C4C6), Color(0xFFF28C54), Color(0xFFD684FF)];
const _dodge = DodgeTransform(padding: 0.12);

ChartOption irisViolinChart({bool grouped = false, bool polar = false}) {
  final source = AssetDataProvider(asset: 'assets/data/antv/species.json');
  final categoryScale = ScaleSpec(domains: _measurements, innerPadding: grouped ? 0.12 : 0.24, outerPadding: grouped ? 0.06 : 0.12);
  final valueScale = ScaleSpec(domains: grouped ? [-0.09, 9.35] : [-0.65, 8.8], nice: false, start0: false, splitCount: 5, interval: 2);
  final colorGroups = grouped ? _species : _measurements;
  final colorField = grouped ? 'species' : 'x';

  return ChartOption(
    padding: polar ? const EdgeInsets.fromLTRB(20, 50, 20, 30) : box.boxPadding,
    coord: [
      if (polar)
        Polar(
          axisStyles: const [
            AxisSpec.ofX(
              label: AxisLabel(inside: false, padding: 8, style: box.boxLabel),
              tick: box.boxTick,
            ),
            AxisSpec.ofY(
              label: AxisLabel(inside: true, padding: 4, style: box.boxLabel),
              tick: null,
              splitLine: box.boxGrid,
            ),
          ],
        )
      else
        box.boxAxes(categoryTitle: 'x', valueTitle: 'y'),
    ],
    title: polar ? const ChartTitle(show: true, text: 'y', textStyle: box.boxTitle, padding: EdgeInsets.zero) : null,
    marks: [
      DensityMark(
        dataProvider: source,
        kdeTransform: KdeRegressionTransform(
          fields: const ['y'],
          groupBy: grouped ? const ['x', 'species'] : const ['x'],
          asFields: const ['sample', 'density'],
          bandwidthPadding: grouped ? 3 : 2.2,
          steps: 64,
        ),
        layoutTransform: DensityLayout(bandWidthRatio: grouped ? (polar ? 0.57 : 0.87) : 0.4),
        expectedStyleType: StyleType.both,
        encoders: [
          ...box.boxPositions(yField: 'sample', categoryScale: categoryScale, valueScale: valueScale),
          if (grouped) _speciesEncoder(),
          box.boxColorEncoder(
            colorField,
            ScaleSpec(
              domains: colorGroups,
              ranges: [
                for (final color in _colors.take(colorGroups.length))
                  PaintStyle(fillColor: color.withValues(alpha: 0.48), strokeColor: color, strokeWidth: 0.9),
              ],
            ),
          ),
        ],
        transforms: grouped ? const [_dodge] : null,
        tooltip: Tooltip(
          item: FieldTooltipItemSpec(titleDim: grouped ? Dim.series : Dim.style, valueDim: Dim.x),
        ),
      ),
      if (grouped)
        BoxMark<Map<String, Object?>>(
          dataProvider: box.boxplotDataProvider(source: source, xField: 'x', yField: 'y', seriesField: 'species', trimWhiskers: false),
          boxType: BoxType.boxplot,
          widthRatio: 0.15,
          encoders: [
            ...box.boxPositions(yField: 'value', categoryScale: categoryScale, valueScale: valueScale),
            _speciesEncoder(),
            Encoder.valueOf(
              dim: Dim.style,
              value: const PaintStyle(fillColor: Color(0x26344152), strokeColor: Color(0x805A616C), strokeWidth: 0.8),
            ),
          ],
          transforms: const [_dodge],
        ),
    ],
    legend: polar ? const Legend(show: false) : _legend(grouped, colorGroups),
    theme: box.boxTheme,
    interactions: [
      ElementHighlight(),
      TooltipInteraction(filter: (item) => item.mark is DensityMark),
    ],
  );
}

Encoder<Map<String, Object?>> _speciesEncoder() => Encoder.of(dim: Dim.series, fieldName: 'species', accessor: (row, _) => row['species']);

Legend _legend(bool grouped, List<String> groups) => Legend(
  type: LegendType.discrete,
  icon: grouped ? ShapeSpec.circle : ShapeSpec.rect,
  hGap: 12,
  itemBuilder: DefaultLegendItemBuilder(
    iconSize: const Size(8, 8),
    iconStyle: (key, _) {
      final index = groups.indexOf(key.value.toString());
      return PaintStyle.fill(fillColor: index < 0 ? _colors.first : _colors[index]);
    },
  ),
);
