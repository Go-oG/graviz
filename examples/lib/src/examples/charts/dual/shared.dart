import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

const queueData = <Map<String, Object?>>[
  {'time': '10:10', 'call': 4, 'waiting': 2, 'people': 2, 'mock': 3},
  {'time': '10:15', 'call': 2, 'waiting': 6, 'people': 3, 'mock': 4},
  {'time': '10:20', 'call': 13, 'waiting': 2, 'people': 5, 'mock': 1},
  {'time': '10:25', 'call': 9, 'waiting': 9, 'people': 1, 'mock': 2},
  {'time': '10:30', 'call': 5, 'waiting': 2, 'people': 3, 'mock': 5},
  {'time': '10:35', 'call': 8, 'waiting': 2, 'people': 1, 'mock': 3},
  {'time': '10:40', 'call': 13, 'waiting': 1, 'people': 2, 'mock': 2},
];

const queueBlue = Color(0xFF3283FF);
const queueTeal = Color(0xFF3DC6C6);
const queueOrange = Color(0xFFF58A50);
const queuePurple = Color(0xFFD685FF);
const queueChartPadding = EdgeInsets.fromLTRB(28, 30, 28, 32);
const queueLegend = Legend(
  icon: ShapeSpec.rect,
  type: LegendType.discrete,
  margin: EdgeInsets.only(bottom: 10),
  itemBuilder: DefaultLegendItemBuilder(
    iconSize: Size.square(8),
    itemGap: 7,
    textStyle: _legendLabel,
  ),
);
const queueTimeAxis = AxisSpec.ofX(
  title: AxisTitle('time', align: Align.center, labelStyle: dualAxisTitleStyle),
  label: dualAxisLabel,
  tick: dualAxisTick,
);
const queueGrid = SplitLine(dash: [3, 3]);
const queueTimeScale = ScaleSpec(innerPadding: 0.18, outerPadding: 0.14);

const dualAxisLabelStyle = LabelStyle(
  textStyle: TextStyle(fontFamily: 'NotoSansSC', color: Color(0xFF96999E), fontSize: 12),
);
const dualAxisTitleStyle = LabelStyle(
  textStyle: TextStyle(fontFamily: 'NotoSansSC', color: Color(0xFF303540), fontSize: 12),
);
const dualAxisLabel = AxisLabel(style: dualAxisLabelStyle, padding: 5);
LabelStyle _legendLabel(SeriesKey series, bool selected) => dualAxisTitleStyle;

const dualAxisTick = AxisTick(
  inside: false,
  tick: MainTick(
    inside: false,
    length: 4,
    style: PaintStyle.stroke(strokeColor: Color(0xFFB5B6B8)),
  ),
);

List<IntervalMark<Map<String, Object?>>> queueBars(
  ConstDataProvider<Map<String, Object?>> data, {
  required ScaleSpec waitingScale,
}) => [
  IntervalMark(
    encoders: [
      xField('time', scale: queueTimeScale),
      yField('waiting', scaleId: 'waiting', scale: waitingScale),
      ...queueSeries('waiting', queueBlue),
    ],
    transforms: const [DodgeTransform()],
    dataProvider: data,
  ),
  IntervalMark(
    encoders: [
      xField('time', scale: queueTimeScale),
      yField(
        'people',
        scaleId: 'people',
        scale: const ScaleSpec(domains: [0, 5], splitCount: 5),
      ),
      ...queueSeries('people', queueTeal),
    ],
    transforms: const [DodgeTransform()],
    dataProvider: data,
  ),
];

List<Encoder<Map<String, Object?>>> queueSeries(String name, Color color) => [
  Encoder.valueOf(dim: Dim.series, value: name),
  Encoder.valueOf(
    dim: Dim.style,
    value: name,
    scaleId: name,
    scale: ScaleSpec(domains: [name], ranges: [color]),
  ),
];
