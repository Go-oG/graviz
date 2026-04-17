import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final labelExample = ExampleItem(
  "面积图特殊标签",
  'assets/previews/charts/area/label.png',
  sourceCode: exampleSources['charts/area/label.dart']!,
  option: _labelOption,
  builder: (_) => areaWithGroupLegend(_labelOption, _regions),
);

const _regions = [
  'New England',
  'Middle Atlantic',
  'South Atlantic',
  'East South Central',
  'West South Central',
  'East North Central',
  'West North Central',
  'Mountain',
  'Pacific',
];
final _labelOption = _buildSpecialLabelArea();

ChartOption _buildSpecialLabelArea() {
  final fields = {
    "Massachusetts",
    "Connecticut",
    "Maine",
    "Rhode Island",
    "New Hampshire",
    "Vermont",
    "New York",
    "Pennsylvania",
    "New Jersey",
    "North Carolina",
    "Virginia",
    "Georgia",
    "Florida",
    "Maryland",
    "South Carolina",
    "West Virginia",
    "District of Columbia",
    "Delaware",
    "Tennessee",
    "Kentucky",
    "Alabama",
    "Mississippi",
    "Texas",
    "Louisiana",
    "Oklahoma",
    "Arkansas",
    "Illinois",
    "Ohio",
    "Michigan",
    "Indiana",
    "Wisconsin",
    "Missouri",
    "Minnesota",
    "Iowa",
    "Kansas",
    "Nebraska",
    "South Dakota",
    "North Dakota",
    "Colorado",
    "Arizona",
    "Utah",
    "New Mexico",
    "Montana",
    "Idaho",
    "Nevada",
    "Wyoming",
    "California",
    "Washington",
    "Oregon",
    "Hawaii",
    "Alaska",
  };
  final regionList = [
    ['Alaska', 'Pacific'],
    ['Alabama', 'East South Central'],
    ['Arkansas', 'West South Central'],
    ['Arizona', 'Mountain'],
    ['California', 'Pacific'],
    ['Colorado', 'Mountain'],
    ['Connecticut', 'New England'],
    ['District of Columbia', 'South Atlantic'],
    ['Delaware', 'South Atlantic'],
    ['Florida', 'South Atlantic'],
    ['Georgia', 'South Atlantic'],
    ['Hawaii', 'Pacific'],
    ['Iowa', 'West North Central'],
    ['Idaho', 'Mountain'],
    ['Illinois', 'East North Central'],
    ['Indiana', 'East North Central'],
    ['Kansas', 'West North Central'],
    ['Kentucky', 'East South Central'],
    ['Louisiana', 'West South Central'],
    ['Massachusetts', 'New England'],
    ['Maryland', 'South Atlantic'],
    ['Maine', 'New England'],
    ['Michigan', 'East North Central'],
    ['Minnesota', 'West North Central'],
    ['Missouri', 'West North Central'],
    ['Mississippi', 'East South Central'],
    ['Montana', 'Mountain'],
    ['North Carolina', 'South Atlantic'],
    ['North Dakota', 'West North Central'],
    ['Nebraska', 'West North Central'],
    ['New Hampshire', 'New England'],
    ['New Jersey', 'Middle Atlantic'],
    ['New Mexico', 'Mountain'],
    ['Nevada', 'Mountain'],
    ['New York', 'Middle Atlantic'],
    ['Ohio', 'East North Central'],
    ['Oklahoma', 'West South Central'],
    ['Oregon', 'Pacific'],
    ['Pennsylvania', 'Middle Atlantic'],
    ['Rhode Island', 'New England'],
    ['South Carolina', 'South Atlantic'],
    ['South Dakota', 'West North Central'],
    ['Tennessee', 'East South Central'],
    ['Texas', 'West South Central'],
    ['Utah', 'Mountain'],
    ['Virginia', 'South Atlantic'],
    ['Vermont', 'New England'],
    ['Washington', 'Pacific'],
    ['Wisconsin', 'East North Central'],
    ['West Virginia', 'South Atlantic'],
    ['Wyoming', 'Mountain'],
  ];
  Map<String, String> regionMap = {};
  for (var item in regionList) {
    regionMap[item[0]] = item[1];
  }

  final foldTransform = FoldTransform(fields, key: "state", value: 'population');

  final dp = AssetDataProvider(
    asset: 'assets/data/antv/population-by-state.json',
    transform: [
      foldTransform,
      MapTransform((d) {
        d['region'] = regionMap[d['state']];
        return d;
      }),
    ],
  );
  final encodes = <Encoder<Map<String, Object?>>>[
    Encoder.of(
      dim: Dim.x,
      fieldName: 'date',
      accessor: (row, _) => DateTime.parse(row['date'] as String).year,
      scale: const ScaleSpec(start0: false, nice: false, interval: 50),
    ),
    yField('population', scale: const ScaleSpec(domains: [0, 1], interval: 0.2)),
    seriesField<Map<String, Object?>>('state'),
    styleField<Map<String, Object?>>('region', scale: const ScaleSpec(domains: _regions)),
  ];

  return ChartOption(
    padding: areaPadding,
    coord: [
      Cartesian(
        axisStyles: [
          AxisSpec.ofX(
            title: const AxisTitle('date', labelStyle: areaAxisTitleStyle),
            label: areaAxisLabel.copyWith(formatter: (year) => (year as num).toStringAsFixed(0)),
            splitLine: areaGrid,
          ),
          const AxisSpec.ofY(
            title: AxisTitle.ofY('population', labelStyle: areaAxisTitleStyle),
            label: areaAxisLabel,
            splitLine: areaGrid,
          ),
        ],
      ),
    ],
    marks: [
      AreaMark<Map<String, Object?>>(
        encoders: encodes,
        dataProvider: dp,
        transforms: [StackMarkTransform(), NormalizeMarkTransform()],
      ),
      LineMark<Map<String, Object?>>(
        encoders: [
          ...encodes.where((encoder) => encoder.dim != Dim.style),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(strokeColor: Color(0x66000000), strokeWidth: 0.6),
          ),
        ],
        dataProvider: dp,
        transforms: [StackMarkTransform(), NormalizeMarkTransform()],
      ),
      PointMark<Map<String, Object?>>(
        encoders: [
          ...encodes.where((encoder) => encoder.dim != Dim.style),
          Encoder.valueOf(dim: Dim.style, value: PaintStyle.empty),
        ],
        dataProvider: dp,
        transforms: [StackMarkTransform(), NormalizeMarkTransform()],
        label: DataLabel(
          text: (e)=>LabelFormatters.ofDim(e, Dim.series),
          selector: FirstLabelSelector(),
          transform: HideOverlapTransform(),
          position: (_) => LabelPosition.centerRight,
          style: (_) => const LabelStyle(
            textStyle: TextStyle(fontFamily: 'NotoSansSC', fontSize: 10, color: Color(0xCC252830)),
          ),
        ),
      ),
    ],
  );
}
