import '../../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

const _sex = [
  {'city': 'A', 'sex': '男', 'value': 52},
  {'city': 'A', 'sex': '女', 'value': 48},
  {'city': 'B', 'sex': '男', 'value': 130},
  {'city': 'B', 'sex': '女', 'value': 70},
];

final _data = ConstDataProvider<Map<String, Object?>>(_sex);

final intervalKeyframeExample = ExampleItem(
  "条帧动画",
  'assets/previews/animation/keyframe/interval_keyframe.gif',
  sourceCode: exampleSources['animation/keyframe/interval_keyframe.dart']!,
  option: ChartOption(
    padding: const EdgeInsets.all(16),
    coord: [_frameCoord('summary'), _frameCoord('detail')],
    composition: TimingKeyframe(
      children: [
        TimingKeyframeItem(key: 'summary', composition: CoordComposition('summary')),
        TimingKeyframeItem(key: 'detail', composition: CoordComposition('detail')),
      ],
      // 详细帧的城市对应汇总帧的元素键，使一根总量柱拆分为两根分组柱
      groupKeyOf: (frame, view, element) =>
          frame.key == 'detail' && element is LeafElement ? element.datum.rowDimData(Dim.x) : null,
    ),
    marks: [
      IntervalMark<Map<String, Object?>>(
        coordId: 'summary',
        dataProvider: _data,
        animation: AnimationSpec.none,
        encoders: [
          ..._positionEncoders(),
          Encoder.of(dim: Dim.animationKey, accessor: (row, _) => row['city']),
        ],
        transforms: [
          GroupXTransform(
            reducers: [ReducerItem.of(dim: Dim.y, reducer: Reducers.sum)],
          ),
        ],
      ),
      IntervalMark<Map<String, Object?>>(
        coordId: 'detail',
        dataProvider: _data,
        animation: AnimationSpec.none,
        encoders: [
          ..._positionEncoders(),
          styleField('sex'),
          Encoder.of(dim: Dim.animationKey, accessor: (row, _) => '${row['city']}-${row['sex']}'),
        ],
        transforms: [const DodgeTransform()],
      ),
    ],
  ),
);

/// 两帧共用坐标值域，保持拆分前后的城市位置和数值高度一致
List<Encoder<Map<String, Object?>>> _positionEncoders() => [
  xField(
    'city',
    scale: const ScaleSpec(type: ScaleType.band, domains: ['A', 'B']),
  ),
  yField('value', scale: const ScaleSpec(domains: [0, 200], nice: false)),
];

Cartesian _frameCoord(String id) {
  const label = AxisLabel(
    style: LabelStyle(
      textStyle: TextStyle(fontFamily: 'NotoSansSC', fontSize: 12, color: Color(0xff667085)),
    ),
  );
  return Cartesian(
    id: id,
    containLabel: true,
    axisStyles: const [
      AxisSpec.ofX(label: label),
      AxisSpec.ofY(label: label, splitLine: SplitLine()),
    ],
  );
}
