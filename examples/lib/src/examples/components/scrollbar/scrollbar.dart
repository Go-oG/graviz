import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../data/asset_data_provider.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';

final scrollbarExample = ExampleItem(
  '滚动条',
  'assets/previews/components/scrollbar/scrollbar.png',
  sourceCode: exampleSources['components/scrollbar/scrollbar.dart']!,
  option: ChartOption(
    animation: AnimationSpec.none,
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(
            tick: null,
            title: AxisTitle('date', align: Align.center),
            label: AxisLabel(formatter: _year, interval: 0),
            splitLine: SplitLine(dash: [2, 3], styleFun: _dateGrid),
          ),
          AxisSpec.ofY(
            title: AxisTitle.ofY('close'),
            splitLine: SplitLine(dash: [2, 3]),
          ),
        ],
        sliders: [
          SliderSpec.scrollbar(
            direction: AxisDim.x,
            ratio: .5,
            thumbRatio: .5,
            trackSize: const Num.fixed(5),
            track: _track,
            selection: _thumb,
          ),
          SliderSpec.scrollbar(
            direction: AxisDim.y,
            align: Align.start,
            ratio: .5,
            beginRatio: .5,
            thumbRatio: .5,
            trackSize: const Num.fixed(5),
            track: _track,
            selection: _thumb,
          ),
        ],
      ),
    ],
    marks: [
      LineMark<Map<String, Object?>>(
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/551d80c6-a6be-4f3c-a82a-abd739e12977.csv',
        ),
        encoders: [
          Encoder.of(
            dim: Dim.x,
            fieldName: 'date',
            accessor: (row, _) => DateTime.parse(row['date'].toString()),
            scale: const ScaleSpec(timeUnit: TimeUnit.day),
          ),
          yField(
            'close',
            scale: const ScaleSpec(domains: [75, 635], start0: false, interval: 50, nice: false),
          ),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.stroke(strokeColor: Color(0xff3285f9), strokeWidth: 1),
          ),
        ],
      ),
    ],
    interactions: const [],
  ),
);

const _track = DefaultSliderTrack(trackStyle: PaintStyle.fill(fillColor: Color(0x00000000)));
const _thumb = DefaultSliderSelection(
  selectionStyle: PaintStyle.fill(fillColor: Color(0xffd5d5d5)),
);

String _year(Object? value) =>
    value is DateTime && value.month == 1 && value.day == 1 ? '${value.year}' : '';

PaintStyle _dateGrid(ScaleData tick) => _year(tick.value).isEmpty
    ? PaintStyle.empty
    : const PaintStyle.stroke(strokeColor: Color(0xffeeeeee));
