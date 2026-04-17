import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final _data = AssetDataProvider(
  asset: 'assets/data/alipay/fbe4a8c1-ce04-4ba3-912a-0b26d6965333.json',
  useJson: true,
);

const _labelStyle = LabelStyle(
  textStyle: TextStyle(fontFamily: 'NotoSansSC', fontSize: 12, color: Color(0xff667085)),
);

final pointKeyframeExample = ExampleItem(
  "点帧动画",
  'assets/previews/animation/keyframe/point_keyframe.gif',
  sourceCode: exampleSources['animation/keyframe/point_keyframe.dart']!,
  option: ChartOption(
    padding: const EdgeInsets.all(16),
    legend: Legend(position: Position.bottom, valueTextStyle: (_, _) => _labelStyle),
    coord: [_frameCoord('average', 'gender'), _frameCoord('samples', 'height')],
    composition: TimingKeyframe(
      direction: KeyframeDirection.alternate,
      iterationCount: 4,
      children: [
        TimingKeyframeItem(key: 'average', composition: CoordComposition('average')),
        TimingKeyframeItem(key: 'samples', composition: CoordComposition('samples')),
      ],
      // 散点按性别关联均值柱，正向拆分、反向合并使用同一组键
      groupKeyOf: (frame, view, element) => frame.key == 'samples' && element is LeafElement
          ? element.datum.rowDimData(Dim.style)
          : null,
    ),
    marks: [
      IntervalMark<Map<String, Object?>>(
        coordId: 'average',
        dataProvider: _data,
        animation: AnimationSpec.none,
        encoders: [
          xField(
            'gender',
            scale: const ScaleSpec(type: ScaleType.band, domains: ['male', 'female']),
          ),
          ..._sharedEncoders(),
          Encoder.of(dim: Dim.animationKey, accessor: (row, _) => row['gender']),
        ],
        transforms: [
          GroupXTransform(
            reducers: [ReducerItem.of(dim: Dim.y, reducer: Reducers.mean)],
          ),
        ],
      ),
      PointMark<Map<String, Object?>>(
        coordId: 'samples',
        dataProvider: _data,
        animation: AnimationSpec.none,
        encoders: [
          xField('height', scale: const ScaleSpec(start0: false)),
          ..._sharedEncoders(),
          Encoder.of(dim: Dim.animationKey, accessor: (row, index) => 'sample-$index'),
          Encoder.valueOf(dim: Dim.shape, value: ShapeSpec.circle),
          Encoder.valueOf(dim: Dim.width, value: 6),
          Encoder.valueOf(dim: Dim.height, value: 6),
        ],
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
  ),
);

/// 共享体重比例尺与性别配色，切换图形时保持数值和颜色含义一致
List<Encoder<Map<String, Object?>>> _sharedEncoders() => [
  yField('weight', scaleId: 'weight'),
  Encoder.of(
    dim: Dim.style,
    fieldName: 'gender',
    accessor: (row, _) => row['gender'],
    scaleId: 'gender',
    scale: const ScaleSpec(domains: ['male', 'female']),
  ),
];

Cartesian _frameCoord(String id, String xTitle) => Cartesian(
  id: id,
  containLabel: true,
  axisStyles: [
    AxisSpec.ofX(
      label: const AxisLabel(style: _labelStyle),
      title: AxisTitle(xTitle, labelStyle: _labelStyle),
    ),
    const AxisSpec.ofY(
      scaleId: 'weight',
      label: AxisLabel(style: _labelStyle),
      title: AxisTitle.ofY('weight', labelStyle: _labelStyle),
      splitLine: SplitLine(),
    ),
  ],
);
