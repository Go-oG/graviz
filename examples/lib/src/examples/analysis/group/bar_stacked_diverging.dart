import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final barStackedDivergingExample = ExampleItem(
  "发散堆叠条形图",
  'assets/previews/analysis/group/bar_stacked_diverging.jpg',
  sourceCode: exampleSources['analysis/group/bar_stacked_diverging.dart']!,
  option: _barStackedDiverging(),
);

ChartOption _barStackedDiverging() {
  return ChartOption(
    marks: [
      IntervalMark<Map<String, Object?>>(
        encoders: [
          xOf((e) => e['question'], scale: ScaleSpec(reverseDomain: true, sortDomain: true)),
          yOf((e) => _signedPercentage(e)),
          styleOf((e) => e['type'], scale: const ScaleSpec(
              domains: [
                'Strongly disagree',
                'Disagree',
                'Neither agree nor disagree',
                'Agree',
                'Strongly agree',
              ],
              ranges: [
                Color(0xffc30d24),
                Color(0xfff3a583),
                Color(0xffcccccc),
                Color(0xff94c6da),
                Color(0xff1770ab),
              ],
            )),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/82c97016-0f99-433b-ab21-9ecf14244610.csv',
        ),
        transforms: [StackMarkTransform()],
      ),
    ],
    coord: [Cartesian(transposed: true)],
    interactions: Interactions.basic(),
  );
}

num _signedPercentage(Map<String, Object?> row) {
  final value = shared.toNum(row['percentage']);
  return switch (row['type']) {
    'Disagree' || 'Strongly disagree' => -value,
    'Neither agree nor disagree' => -value / 2,
    _ => value,
  };
}
