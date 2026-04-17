import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

const _states = ['CA', 'TX', 'NY', 'FL', 'PA', 'IL'];
const _ages = ['<10', '10–19', '20–29', '30–39', '40–49', '50–59', '60–69', '70–79', '≥80'];

final academyExample = ExampleItem(
  '学术风格',
  'assets/previews/style/themes/academy.png',
  sourceCode: exampleSources['style/themes/academy.dart']!,
  option: ChartOption(
    padding: const EdgeInsets.fromLTRB(12, 10, 14, 12),
    theme: ChartTheme.light.copyWith(
      palette: const [
        Color(0xff466c9a),
        Color(0xffee822e),
        Color(0xffdb4a4d),
        Color(0xff6caea8),
        Color(0xff529847),
        Color(0xffe8c342),
        Color(0xffa36b95),
        Color(0xfffd8d9b),
        Color(0xff8f6855),
      ],
      legendTextStyle: _label,
    ),
    legend: const Legend(
      icon: ShapeSpec.circle,
      maxWidth: null,
      hGap: 8,
      margin: EdgeInsets.only(left: 52, bottom: 8),
      title: DefaultLegendTitle(text: 'age', style: _title, gap: 4),
    ),
    coord: [
      Cartesian(
        axisStyles: [
          const AxisSpec.ofX(
            title: AxisTitle('state', align: Align.center, labelStyle: _title),
            line: AxisLine(style: _axisLine),
            label: AxisLabel(style: _label, padding: 5),
            tick: null,
          ),
          AxisSpec.ofY(
            title: const AxisTitle.ofY('population', labelStyle: _title),
            line: const AxisLine(style: _axisLine),
            label: AxisLabel(style: _label, formatter: _formatPopulation),
            splitLine: const SplitLine(s1: _grid, s2: _grid),
            tick: null,
          ),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/f129b517-158d-41a9-83a3-3294d639b39e.csv',
          transform: [
            FilterTransform((row) => _states.contains(row['state'])),
            MapTransform((row) => {...row, 'age': (row['age'] as String).replaceAll('-', '–')}),
          ],
        ),
        encoders: [
          xField(
            'state',
            scale: const ScaleSpec(domains: _states, innerPadding: 0.11, outerPadding: 0.09),
          ),
          yField(
            'population',
            scale: const ScaleSpec(domains: [0, 5820000], nice: false, splitCount: 12),
          ),
          styleField('age', scale: const ScaleSpec(domains: _ages)),
        ],
        transforms: [const DodgeTransform()],
      ),
    ],
    interactions: [LegendFilter(), ElementHighlight(), TooltipInteraction()],
  ),
);

const _grid = PaintStyle.stroke(strokeColor: Color(0xffd5d5d5));
const _axisLine = PaintStyle.stroke(strokeColor: Color(0xff757575));
const _label = LabelStyle(
  textStyle: TextStyle(color: Color(0xff1a1a1a), fontSize: 11, fontFamily: 'NotoSansSC'),
);
const _title = LabelStyle(
  textStyle: TextStyle(
    color: Color(0xff121212),
    fontSize: 12,
    fontWeight: FontWeight.bold,
    fontFamily: 'NotoSansSC',
  ),
);

String? _formatPopulation(Object? value) {
  if (value is! num) return null;
  if (value == 0) return '0';
  if (value < 1000000) return '${value ~/ 1000}k';
  final millions = value / 1000000;
  return '${millions.toStringAsFixed(millions % 1 == 0 ? 0 : 1)}M';
}
