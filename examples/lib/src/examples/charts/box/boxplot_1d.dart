import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart' hide Tooltip;

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final boxplot1dExample = ExampleItem(
  '一维箱线图',
  'assets/previews/charts/box/boxplot_1d.png',
  sourceCode: exampleSources['charts/box/boxplot_1d.dart']!,
  option: _option,
  builder: (_) => Center(
    child: SizedBox(height: 226, width: double.infinity, child: Chart(_option)),
  ),
);

const _category = ScaleSpec(innerPadding: 0.28, outerPadding: 0.14);
const _speed = ScaleSpec(domains: [646, 1099], start0: false, nice: false, interval: 100);
final _option = _boxplot1D();

ChartOption _boxplot1D() {
  final source = AssetDataProvider(asset: shared.morleyUrl);
  return ChartOption(
    padding: const EdgeInsets.fromLTRB(15, 33, 32, 25),
    marks: [
      shared.boxMark(
        shared.boxplotDataProvider(
          source: source,
          xField: 'x',
          yField: 'Speed',
          filter: (row) => row['Expt'] == 1,
          fallbackX: '',
        ),
        yField: 'value',
        categoryScale: _category,
        valueScale: _speed,
        color: const Color(0xFFAEAEAE),
      ),
      shared.outlierMark(
        shared.outlierDataProvider(
          source: source,
          xField: 'x',
          yField: 'Speed',
          filter: (row) => row['Expt'] == 1,
          fallbackX: '',
        ),
        categoryScale: _category,
        valueScale: _speed,
        color: shared.boxStroke,
      ),
    ],
    coord: [shared.boxAxes(valueTitle: 'Speed', horizontal: true)],
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
  );
}
