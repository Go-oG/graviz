import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final roseExample = ExampleItem("玫瑰图", 'assets/previews/charts/rose/rose.png', sourceCode: exampleSources['charts/rose/rose.dart']!, option: _build());

ChartOption _build() {
  return ChartOption(
    marks: [
      IntervalMark<Map<String, Object?>>(
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (e, _) => e['year'].toString(), scale: const ScaleSpec(outerPadding: 0.05)),
          Encoder.of(
            dim: Dim.y,
            accessor: (e, _) => e['people'],
            scale: const ScaleSpec(type: ScaleType.power, base: 0.5, nice: false),
          ),
          Encoder.valueOf(dim: Dim.style, value: const Color(0xFF3284F8)),
        ],
        transforms: [
          GroupXTransform(
            reducers: [ReducerItem(resultDim: Dim.y, valueDim: Dim.y, reducer: Reducers.sum)],
          ),
        ],
        dataProvider: AssetDataProvider(asset: 'assets/data/alipay/87b2ff47-2a33-4509-869c-dae4cdd81163.csv'),
      ),
    ],
    title: const ChartTitle(
      show: true,
      text: 'sum of people',
      textStyle: LabelStyle(textStyle: roseText),
      margin: EdgeInsets.only(top: 24),
      padding: EdgeInsets.zero,
    ),
    coord: [
      Polar(
        centerY: const Num.percent(0.48),
        outerRadius: const Num.percent(0.9),
        axisStyles: const [
          AxisSpec.ofX(
            label: AxisLabel(inside: false, style: roseAxisText, padding: 5),
            tick: AxisTick(inside: false, tick: roseTick),
          ),
          AxisSpec.ofY(
            label: AxisLabel(inside: false, style: roseAxisText, padding: 4, showMinLabel: false),
            tick: null,
            splitLine: roseGrid,
          ),
        ],
      ),
    ],
  );
}
