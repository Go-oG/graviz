import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final lineVarSizeFacetExample = ExampleItem(
  '轨迹图',
  'assets/previews/charts/line/line_var_size_facet.png',
  sourceCode: exampleSources['charts/line/line_var_size_facet.dart']!,
  option: _buildTrajectories(),
);

const _sites = ['University Farm', 'Waseca', 'Morris', 'Crookston', 'Grand Rapids', 'Duluth'];
const _varieties = [
  'Manchuria',
  'Glabron',
  'Svansota',
  'Velvet',
  'Trebi',
  'No. 457',
  'No. 462',
  'Peatland',
  'No. 475',
  'Wisconsin No. 38',
];
const _deltaColors = [Color(0xFF67001F), Color(0xFFEF8A62), Color(0xFFF7F7F7), Color(0xFF67A9CF), Color(0xFF053061)];

ChartOption _buildTrajectories() {
  return ChartOption(
    padding: linePadding,
    theme: lineTheme,
    legend: lineColorLegend(
      'yield delta',
      range: const LegendRange(min: -20, max: 20, gradient: LinearGradient(colors: _deltaColors)),
    ),
    coord: [
      Cartesian(
        padding: const EdgeInsets.fromLTRB(16, 31, 40, 49),
        axisStyles: [
          AxisSpec.ofX(
            label: AxisLabel(style: lineValueLabel, formatter: _yearLabel),
            line: null,
          ),
          AxisSpec.ofX(
            scaleId: 'site',
            align: Align.end,
            title: const AxisTitle('site', align: Align.center, labelStyle: lineTitle),
            label: AxisLabel(style: lineValueLabel, formatter: _siteLabel),
            line: null,
          ),
          AxisSpec.ofY(
            title: const AxisTitle.ofY('variety', labelStyle: lineTitle),
            label: AxisLabel(style: lineValueLabel, formatter: _varietyLabel, labelExtendSize: 106),
            line: null,
          ),
        ],
      ),
    ],
    marks: [
      AreaMark<Map<String, Object?>>(
        encoders: [
          xField(
            'position',
            scale: const ScaleSpec(domains: [-0.5, 11.5], nice: false, tickMethod: LineIntervalTicks(1)),
          ),
          yField(
            'band',
            scale: const ScaleSpec(domains: [-0.5, 9.5], nice: false, tickMethod: LineIntervalTicks(1)),
          ),
          seriesField('trajectory'),
          Encoder.of(
            dim: Dim.style,
            accessor: (row, _) => row['delta'],
            scale: ScaleSpec(
              type: ScaleType.color,
              domains: const [-20, 20],
              ranges: _deltaColors,
              colorInterpolator: Palette.rdBu(),
            ),
          ),
        ],
        dataProvider: AssetDataProvider(asset: 'assets/data/antv/barley.json', transform: [LineDataTransform(_bands)]),
      ),
      PointMark<int>(
        encoders: [
          Encoder.of(
            dim: Dim.x,
            scaleId: 'site',
            accessor: (x, _) => x + 0.5,
            scale: const ScaleSpec(domains: [-0.5, 11.5], nice: false, tickMethod: _SiteTicks()),
          ),
          Encoder.valueOf(dim: Dim.y, value: 0),
          Encoder.valueOf(dim: Dim.style, value: PaintStyle.empty),
        ],
        dataProvider: ConstDataProvider([for (var site = 0; site < _sites.length; site++) site * 2]),
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
  );
}

List<Map<String, Object?>> _bands(List<Map<String, Object?>> rows) {
  final groups = <(String, String), Map<int, num>>{};
  for (final row in rows) {
    final key = (row['site'] as String, row['variety'] as String);
    groups.putIfAbsent(key, () => {})[row['year'] as int] = row['yield'] as num;
  }
  return [
    for (final entry in groups.entries)
      for (final year in [1931, 1932])
        {
          'position': _sites.indexOf(entry.key.$1) * 2 + year - 1931,
          'trajectory': entry.key,
          'delta': entry.value[1932]! - entry.value[1931]!,
          'band': [
            _varieties.length - 1 - _varieties.indexOf(entry.key.$2) - _halfWidth(entry.value, year),
            _varieties.length - 1 - _varieties.indexOf(entry.key.$2) + _halfWidth(entry.value, year),
          ],
        },
  ];
}

class _SiteTicks implements TickMethod {
  const _SiteTicks();

  @override
  List<num> ticks(num start, num stop, [int? count, TickOption? options]) => [
    for (var i = 0; i < _sites.length; i++) 2 * i + 0.5,
  ];
}

String _siteLabel(Object? value) {
  final position = value as num;
  final index = (position / 2).floor();
  return index >= 0 && index < _sites.length ? _sites[index] : '';
}

String _yearLabel(Object? value) {
  final position = value as num;
  if (position % 1 != 0) return '';
  return position.toInt().isEven ? '1931' : '1932';
}

String _varietyLabel(Object? value) {
  final position = value as num;
  final index = (position.round()).clamp(0, _varieties.length - 1);
  return _varieties[_varieties.length - 1 - index];
}

double _halfWidth(Map<int, num> yields, int year) {
  final change = yields[year]! - yields[year == 1931 ? 1932 : 1931]!;
  return (0.035 + change * 0.015).clamp(0.015, 0.2);
}
