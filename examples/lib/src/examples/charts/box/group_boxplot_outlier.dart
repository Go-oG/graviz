import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final groupBoxplotOutlierExample = ExampleItem(
  '带异常点分组箱线图',
  'assets/previews/charts/box/group_boxplot_outlier.png',
  sourceCode: exampleSources['charts/box/group_boxplot_outlier.dart']!,
  option: _groupBoxplotOutlier(),
);

const _sexes = ['MALE', 'FEMALE', 'null'];
const _species = ScaleSpec(domains: ['Adelie', 'Chinstrap', 'Gentoo'], innerPadding: 0.13, outerPadding: 0.12);
const _lengths = ScaleSpec(domains: [171, 231], start0: false, nice: false, interval: 10);

ChartOption _groupBoxplotOutlier() {
  final source = AssetDataProvider(asset: _penguinsUrl);
  return ChartOption(
    marks: [
      shared.boxMark(
        shared.boxplotDataProvider(source: source, xField: 'species', yField: 'flipper_length_mm', seriesField: 'sex'),
        xField: 'species',
        yField: 'value',
        seriesField: 'sex',
        categoryScale: _species,
        valueScale: _lengths,
        colors: shared.boxColors(_sexes),
        transforms: const [_SexSlots()],
      ),
      shared.outlierMark(
        shared.outlierDataProvider(source: source, xField: 'species', yField: 'flipper_length_mm', seriesField: 'sex'),
        xField: 'species',
        yField: 'value',
        seriesField: 'sex',
        categoryScale: _species,
        valueScale: _lengths,
        colors: shared.boxColors(_sexes, outline: true),
        transforms: const [_SexSlots()],
      ),
    ],
    coord: [shared.boxAxes(categoryTitle: 'species', valueTitle: 'flipper_length_mm', horizontal: true)],
    padding: shared.boxPadding,
    legend: shared.boxLegend(_sexes),
    theme: shared.boxTheme,
    interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
    toolTip: Tooltip(confine: true),
  );
}

const _penguinsUrl = 'assets/data/antv/penguins.json';

class _SexSlots extends MarkTransform {
  const _SexSlots();

  @override
  Set<Dim> get dataDimSets => {Dim.x, Dim.series};

  @override
  List<Datum> onPostScaled(Context context, Mark mark, List<Datum> input, TransformScope scope) {
    for (final datum in input) {
      final position = datum.xList.singleOrNull;
      final band = position?.band;
      final index = _sexes.indexOf(datum.rowDimData(Dim.series).toString());
      if (position == null || band == null || index < 0) continue;

      // 箱体和异常点共用三个固定槽位，缺少某个系列的组也保留对应位置
      final width = band.range / _sexes.length;
      final slot = ScaleBand(
        index: band.index,
        allBandCount: band.allBandCount,
        start: band.start.value + width * (index + 0.05),
        end: band.start.value + width * (index + 0.95),
      );
      datum.xList = [position.copyWith(pos: slot.center, band: slot)];
    }
    return input;
  }
}
