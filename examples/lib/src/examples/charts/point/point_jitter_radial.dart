import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

final pointJitterRadialExample = ExampleItem(
  '径向扰动散点图',
  'assets/previews/charts/point/point_jitter_radial.png',
  sourceCode: exampleSources['charts/point/point_jitter_radial.dart']!,
  option: ChartOption(
    marks: [
      PointMark<Map<String, Object?>>(
        encoders: [
          xField(
            'clarity',
            scale: ScaleSpec(domains: _clarityColors.keys.toList(), innerPadding: 0),
          ),
          Encoder.valueOf(dim: Dim.y, value: 'radius', scale: const ScaleSpec(innerPadding: 0)),
          Encoder.valueOf(dim: Dim.width, value: 6),
          Encoder.valueOf(dim: Dim.height, value: 6),
          styleField(
            'clarity',
            scale: ScaleSpec(
              domains: _clarityColors.keys.toList(),
              ranges: [
                for (final color in _clarityColors.values) PaintStyle.stroke(strokeColor: color),
              ],
            ),
          ),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/antv/diamond.json',
          idGetter: (row) => row['name'].toString(),
        ),
        transforms: const [JitterXYTransform()],
      ),
    ],
    coord: [
      Polar(
        outerRadius: const Num.percent(0.87),
        axisStyles: [
          AxisSpec.ofX(
            tick: AxisTick(inside: false, tick: MainTick(inside: false)),
            label: AxisLabel(
              layout: AngleLabelLayout.tangent,
              style: LabelStyle(
                textStyle: TextStyle(
                  fontFamily: 'NotoSansSC',
                  color: Color(0xff8a8d93),
                  fontSize: 12,
                ),
              ),
            ),
          ),
          AxisSpec.ofY(enable: false),
        ],
      ),
    ],
  ),
);

const _clarityColors = {
  'VS2': Color(0xff2888fe),
  'VVS1': Color(0xff20c5ca),
  'SI2': Color(0xfff58a55),
  'VS1': Color(0xffd687fe),
  'IF': Color(0xff8b79ff),
  'VVS2': Color(0xff6ac850),
  'I1': Color(0xffcc9c3a),
  'SI1': Color(0xfff97ac9),
};
