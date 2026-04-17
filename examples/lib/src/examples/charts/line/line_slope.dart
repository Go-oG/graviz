import 'dart:ui';

import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final lineSlopeExample = ExampleItem(
  '斜率图',
  'assets/previews/charts/line/line_slope.png',
  sourceCode: exampleSources['charts/line/line_slope.dart']!,
  option: _buildSlope(),
);

ChartOption _buildSlope() {
  final provider = AssetDataProvider(asset: 'assets/data/alipay/f0bbdcaa-9dbf-4d44-95c1-ac2e26765023.csv');
  final positions = <Encoder<Map<String, Object?>>>[
    Encoder.of(
      dim: Dim.x,
      fieldName: 'year',
      accessor: (row, _) => row['year'],
      scale: const ScaleSpec(domains: [1967.7, 1981.4], nice: false, tickMethod: _YearTicks()),
    ),
    yField(
      'receipts',
      scale: const ScaleSpec(domains: [19.9, 58.2], nice: false, tickMethod: LineIntervalTicks(10)),
    ),
  ];
  return ChartOption(
    padding: linePadding,
    theme: lineTheme,
    coord: [
      lineAxes(
        'year',
        'receipts',
        xFormat: (value) => switch (value) {
          1970 || 1979 => (value as num).round().toString(),
          _ => '',
        },
      ),
    ],
    marks: [
      LineMark<Map<String, Object?>>(
        encoders: [
          ...positions,
          Encoder.valueOf(dim: Dim.style, value: const Color(0xFF111111)),
          seriesField('country'),
        ],
        dataProvider: provider,
      ),
      PointMark<Map<String, Object?>>(
        clip: false,
        encoders: [
          ...positions,
          Encoder.valueOf(dim: Dim.style, value: PaintStyle.empty),
          Encoder.of(
            dim: Dim.label,
            accessor: (row, _) =>
                row['year'] == 1970 ? "${row['country']} ${row['receipts']}" : "${row['receipts']} ${row['country']}",
          ),
        ],
        dataProvider: provider,
        label: DataLabel.of(
          dim: Dim.label,
          offset: (element) {
            final row = (element as LeafElement).datum.origin as Map<String, Object?>;
            final country = row['country'];
            final shift = row['year'] == 1970
                ? switch (country) {
                    'Belgium' || 'Italy' => -7.0,
                    'Finland' || 'United States' => 7.0,
                    'Greece' => -4.0,
                    'Switzerland' => 5.0,
                    _ => 0.0,
                  }
                : switch (country) {
                    'France' || 'Canada' => -7.0,
                    'Germany' || 'Italy' => 7.0,
                    _ => 0.0,
                  };
            return Offset(0, shift);
          },
          position: (element) => (element as LeafElement).datum.rowDimData(Dim.x) == 1970
              ? LabelPosition.centerLeft
              : LabelPosition.centerRight,
        ),
      ),
    ],
  );
}

class _YearTicks implements TickMethod {
  const _YearTicks();

  @override
  List<num> ticks(num start, num stop, [int? count, TickOption? options]) => const [1970, 1979];
}
