import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../data/asset_data_provider.dart';
import '../../../data/radars_data.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

final areaRadialExample = ExampleItem(
  "径向面积图",
  'assets/previews/charts/radar/area_radial.png',
  sourceCode: exampleSources['charts/radar/area_radial.dart']!,
  option: _build(),
);

ChartOption _build() {
  final dp = AssetDataProvider(
    asset: 'assets/data/antv/seasonal-weather.json',
    transform: [MapTransform(RadarsData.parseWeatherRow)],
  );
  final date = Encoder<Map<String, Object?>>.of(
    dim: Dim.x,
    fieldName: 'date',
    accessor: (e, _) {
      // 日数据和月刻度使用同一日历，避免首月刻度因时区偏移落在值域外
      final date = e['date'] as DateTime;
      return DateTime(date.year, date.month, date.day);
    },
    scale: ScaleSpec(domains: [DateTime(2000), DateTime(2001)], timeUnit: TimeUnit.month),
  );
  const temperature = ScaleSpec(domains: [30, 105], start0: false, nice: false, interval: 10, splitCount: 8);

  return ChartOption(
    marks: [
      AreaMark<Map<String, Object?>>(
        encoders: [
          date,
          Encoder.of(
            dim: Dim.y,
            fieldName: 'temperature',
            accessor: (e, _) => [e['minmin'], e['maxmax']],
            scale: temperature,
          ),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.fill(fillColor: Color(0x227B95B5)),
          ),
        ],
        dataProvider: dp,
      ),
      AreaMark<Map<String, Object?>>(
        encoders: [
          date,
          Encoder.of(
            dim: Dim.y,
            fieldName: 'temperature',
            accessor: (e, _) => [e['min'], e['max']],
            scale: temperature,
          ),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.fill(fillColor: Color(0x557D98BC)),
          ),
        ],
        dataProvider: dp,
      ),
      LineMark<Map<String, Object?>>(
        encoders: [
          date,
          Encoder.of(dim: Dim.y, fieldName: 'avg', accessor: (e, _) => e['avg'], scale: temperature),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(strokeColor: Color(0xFF4D7FAD), strokeWidth: 1),
          ),
        ],
        dataProvider: dp,
      ),
    ],
    coord: [
      Polar(
        centerX: const Num.percent(0.488),
        centerY: const Num.percent(0.492),
        innerRadius: const Num.percent(0.384),
        axisStyles: [
          const AxisSpec.ofX(
            align: Align.start,
            tick: null,
            label: AxisLabel(
              inside: false,
              layout: AngleLabelLayout.radial,
              showMinLabel: true,
              showMaxLabel: false,
              padding: 2,
              style: _axisText,
              formatter: _monthLabel,
            ),
            splitLine: SplitLine(s1: _monthGrid, s2: _monthGrid),
          ),
          AxisSpec.ofY(
            tick: null,
            label: AxisLabel(
              inside: true,
              padding: 1,
              style: _axisText,
              formatter: (value) {
                if (value is! num || value < 40) return '';
                return value == 100 ? '100°F' : value.toStringAsFixed(0);
              },
            ),
            splitLine: SplitLine(styleFun: (tick) => (tick.value as num) < 40 ? PaintStyle.empty : _temperatureGrid),
          ),
        ],
      ),
    ],
    interactions: [
      TooltipInteraction(shared: true),
      AxisIndicatorInteraction(indicators: [Indicator(axisDim: AxisDim.x)]),
    ],
  );
}

const _axisText = LabelStyle(
  textStyle: TextStyle(color: Color(0xFF555B61), fontSize: 9, fontFamily: 'NotoSansSC'),
);
const _temperatureGrid = PaintStyle.stroke(strokeColor: Color(0xFFEEF0F2), strokeWidth: 0.8);
const _monthGrid = PaintStyle.stroke(strokeColor: Color(0xFFE0E5EA), strokeWidth: 0.8);
const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String? _monthLabel(Object? value) {
  if (value is! DateTime) return null;
  return value.month == 1 ? value.year.toString() : _months[value.month - 1];
}
