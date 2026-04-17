import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/widgets.dart' hide Align;
import 'package:graviz/graviz.dart' hide Stack;

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final stackedRoseExample = ExampleItem(
  "堆叠玫瑰图",
  'assets/previews/charts/rose/stacked_rose.png',
  sourceCode: exampleSources['charts/rose/stacked_rose.dart']!,
  option: _option,
  builder: (_) => const _StackedRose(),
);

const _innerRadius = 0.4;
const _plotPadding = 4.0;
const _ageColors = {
  'Under 5 Years': Color(0xFF9AAFC7),
  '5 to 13 Years': Color(0xFF8F8FAA),
  '14 to 17 Years': Color(0xFF83708D),
  '18 to 24 Years': Color(0xFF755172),
  '25 to 44 Years': Color(0xFFAA6560),
  '45 to 64 Years': Color(0xFFD97B4D),
  '65 Years and Over': Color(0xFFFF9234),
};
final _option = _build();
final _compactOption = _build(showAllStates: false);
final _population = AssetDataProvider(
  asset: 'assets/data/alipay/d582a447-2057-4a74-97ed-1d73a5459ea4.csv',
  transform: [FoldTransform(_ageColors.keys.toSet(), key: 'Age', value: 'Population')],
);

ChartOption _build({bool showAllStates = true}) {
  return ChartOption(
    marks: [
      IntervalMark<Map<String, Object?>>(
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (e, _) => e['State'], scale: const ScaleSpec(outerPadding: 0.05)),
          Encoder.of(
            dim: Dim.y,
            accessor: (e, _) => e['Population'],
            scale: const ScaleSpec(type: ScaleType.power, base: 0.5, nice: false, splitCount: 3),
          ),
          Encoder.of(
            dim: Dim.style,
            accessor: (e, _) => e['Age'],
            scale: ScaleSpec(domains: _ageColors.keys.toList(), ranges: _ageColors.values.toList()),
          ),
        ],
        dataProvider: _population,
        transforms: const [StackMarkTransform()],
      ),
    ],
    coord: [
      Polar(
        innerRadius: const Num.percent(_innerRadius),
        padding: const EdgeInsets.all(_plotPadding),
        axisStyles: [
          AxisSpec.ofX(
            label: AxisLabel(
              layout: AngleLabelLayout.radial,
              inside: false,
              style: roseAxisText,
              padding: 12,
              interval: showAllStates ? 0 : -1,
              hideOverLap: !showAllStates,
            ),
            tick: const AxisTick(tick: roseTick),
            align: Align.start,
          ),
          const AxisSpec.ofY(
            label: AxisLabel(inside: false, style: roseAxisText, padding: 0, showMinLabel: false),
            tick: null,
            splitLine: roseGrid,
          ),
        ],
      ),
    ],
  );
}

class _StackedRose extends StatelessWidget {
  const _StackedRose();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 26, bottom: 4),
      child: Column(
        children: [
          const Text('Population', style: roseText),
          const SizedBox(height: 12),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => Stack(
                fit: StackFit.expand,
                children: [
                  Chart(constraints.biggest.shortestSide >= 620 ? _option : _compactOption),
                  Center(
                    child: SizedBox.square(
                      dimension: (constraints.biggest.shortestSide - 2 * _plotPadding).clamp(0.0, double.infinity) * _innerRadius * 0.7,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final entry in _ageColors.entries)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 3),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ColoredBox(color: entry.value, child: const SizedBox.square(dimension: 8)),
                                    const SizedBox(width: 8),
                                    Text(entry.key, style: roseText),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
