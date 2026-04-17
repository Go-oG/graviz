import '../../../model/base.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final _microTimeOrigin = DateTime.parse('2023-06-28 03:30:33');

final barRangeMicroExample = ExampleItem(
  "微秒级区间条形图",
  'assets/previews/charts/bar/bar_range_micro.png',
  sourceCode: exampleSources['charts/bar/bar_range_micro.dart']!,
  option: ChartOption(
    marks: [
      IntervalMark<Map<String, Object>>(
        encoders: [
          yField('task'),
          Encoder.of(
            dim: Dim.x,
            accessor: (e, _) {
              final st = DateTime.parse(e['startTime'] as String);
              final et = DateTime.parse(e['endTime'] as String);
              return [st.difference(_microTimeOrigin).inMicroseconds, et.difference(_microTimeOrigin).inMicroseconds];
            },
            scale: const ScaleSpec(type: ScaleType.linear, start0: false, nice: false),
          ),
          styleField('status'),
        ],
        dataProvider: ConstDataProvider([
          {
            "task": "task0",
            "startTime": "2023-06-28 03:30:33.900123",
            "endTime": "2023-06-28 03:30:33.900678",
            "status": "0",
          },
          {
            "task": "task0",
            "startTime": "2023-06-28 03:30:33.901123",
            "endTime": "2023-06-28 03:30:33.902678",
            "status": "1",
          },
        ]),
      ),
    ],
  ),
);
