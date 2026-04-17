import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final renderExample = ExampleItem(
  '坐标轴标签自定义渲染',
  'assets/previews/components/axis/render.png',
  sourceCode: exampleSources['components/axis/render.dart']!,
  option: ChartOption(
    legend: const Legend(show: false),
    animation: AnimationSpec.none,
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(
            tick: null,
            label: AxisLabel(
              interval: 0,
              style: LabelStyle(
                textStyle: TextStyle(
                  color: Color(0xff707070),
                  fontSize: 14,
                  fontFamily: 'NotoSansSC',
                ),
                decoration: BoxDecoration(color: Color(0xffeaeaea)),
              ),
            ),
          ),
          AxisSpec.ofY(enable: false),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        dataProvider: ConstDataProvider(const [
          {'year': '1951 年', 'value': 38},
          {'year': '1952 年', 'value': 52},
          {'year': '1956 年', 'value': 61},
          {'year': '1957 年', 'value': 145},
          {'year': '1958 年', 'value': 48},
        ]),
        encoders: [
          xField('year'),
          yField('value', scale: const ScaleSpec(domains: [0, 145], nice: false)),
          styleField(
            'year',
            scale: const ScaleSpec(
              ranges: [
                Color(0xff2688f8),
                Color(0xff25c5c8),
                Color(0xfff39159),
                Color(0xffd687fe),
                Color(0xff7e6cfc),
              ],
            ),
          ),
          Encoder.valueOf(dim: Dim.maxWidth, value: 60),
        ],
      ),
    ],
    interactions: const [],
  ),
);
