import '../../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Animation, Tooltip;
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

const _events = [
  {'name': 'event planning', 'startTime': 1, 'endTime': 4},
  {'name': 'layout logistics', 'startTime': 3, 'endTime': 13},
  {'name': 'select vendors', 'startTime': 5, 'endTime': 8},
  {'name': 'hire venue', 'startTime': 9, 'endTime': 13},
  {'name': 'hire caterer', 'startTime': 10, 'endTime': 14},
  {'name': 'hire event decorators', 'startTime': 12, 'endTime': 17},
  {'name': 'rehearsal', 'startTime': 14, 'endTime': 16},
  {'name': 'event celebration', 'startTime': 17, 'endTime': 18},
];

final _maxDuration = _events
    .map((event) => (event['endTime'] as int) - (event['startTime'] as int))
    .reduce((a, b) => a > b ? a : b);

const _axisLabelStyle = LabelStyle(
  textStyle: TextStyle(fontFamily: 'NotoSansSC', fontSize: 11, color: Color(0xff667085)),
);

final ganttExample = ExampleItem(
  "甘特图动画",
  'assets/previews/charts/timeline/gantt.gif',
  sourceCode: exampleSources['charts/timeline/gantt.dart']!,
  option: ChartOption(
    padding: const EdgeInsets.all(16),
    marks: [
      IntervalMark<Map<String, Object?>>(
        animation: const AnimationSpec(enter: AnimData(animation: GrowInYAnimation()), update: null, exit: null),
        encoders: [
          xField('name', scale: const ScaleSpec(type: ScaleType.band, outerPadding: 0.1)),
          yFields(['endTime', 'startTime'], scale: const ScaleSpec(start0: false, nice: false, minInterval: 1)),
          styleField('name'),
          Encoder.of(
            dim: Dim.enterDuration,
            accessor: (e, _) {
              final int st = e['startTime'] as int;
              final int et = e['endTime'] as int;
              return et - st;
            },
            // 显式加入零基线，避免最短任务被映射成零时长
            scale: ScaleSpec(domains: [0, _maxDuration], ranges: const [0, 3000]),
          ),
          Encoder.of(
            dim: Dim.enterDelay,
            accessor: (e, _) => e['startTime'],
            scale: const ScaleSpec(ranges: [0, 1000]),
          ),
        ],
        dataProvider: ConstDataProvider<Map<String, Object?>>(_events),
      ),
    ],
    coord: [
      Cartesian(
        transposed: true,
        containLabel: true,
        axisStyles: const [
          AxisSpec.ofX(tick: null, label: AxisLabel(interval: 0, hideOverLap: false, style: _axisLabelStyle)),
          AxisSpec.ofY(
            label: AxisLabel(style: _axisLabelStyle),
            splitLine: SplitLine(),
          ),
        ],
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: false)],
  ),
);
