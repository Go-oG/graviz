import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final lineExample = _line();

ExampleItem _line() {
  final data = AssetDataProvider(asset: 'assets/data/antv/doughnut-purchases.json');
  final positionEncoders = <Encoder<Map<String, Object?>>>[
    Encoder.of(dim: Dim.x, accessor: (e, _) => e['year'], fieldName: 'year'),
    Encoder.of(
      dim: Dim.y,
      accessor: (e, _) => e['count'],
      fieldName: 'count',
      scale: const ScaleSpec(start0: true, nice: true),
    ),
  ];
  final colorEncoder = Encoder<Map<String, Object?>>.of(
    dim: Dim.style,
    accessor: (e, _) => e['year'],
    fieldName: 'year',
    scale: const ScaleSpec(
      type: ScaleType.ordinal,
      ranges: [
        Color(0xff1783ff),
        Color(0xff00c9c9),
        Color(0xfff0884d),
        Color(0xffd580ff),
        Color(0xff7863ff),
        Color(0xff60c42d),
        Color(0xffbd8f24),
        Color(0xffff80ca),
        Color(0xff2491b3),
        Color(0xff17c76f),
      ],
    ),
  );
  return ExampleItem(
    '折线图动画',
    'assets/previews/animation/group/line.gif',
    sourceCode: exampleSources['animation/group/line.dart']!,
    option: ChartOption(
      marks: [
        LineMark<Map<String, Object?>>(
          encoders: [
            ...positionEncoders,
            Encoder.valueOf(dim: Dim.series, value: 'purchases'),
            // 每段使用起点年份的颜色，对应 G2 的 gradientColor: 'start'
            colorEncoder,
            Encoder.valueOf(dim: Dim.width, value: 2),
          ],
          dataProvider: data,
          lineStyle: const MonotoneXCurve(smooth: 1),
          animation: const AnimationSpec(
            enter: AnimData(animation: PathGrowAnimation(), duration: Duration(milliseconds: 3000)),
          ),
        ),
        PointMark<Map<String, Object?>>(
          encoders: [
            ...positionEncoders,
            colorEncoder,
            Encoder.valueOf(dim: Dim.shape, value: ShapeSpec.circle),
          ],
          dataProvider: data,
          transforms: const [StackEnterTransform()],
          animation: const AnimationSpec(
            enter: AnimData(animation: FadeInAnimation(), duration: Duration(milliseconds: 300)),
          ),
        ),
        TextMark<Map<String, Object?>>(
          encoders: [
            ...positionEncoders,
            Encoder.of(dim: Dim.label, accessor: (e, _) => e['year']),
          ],
          dataProvider: data,
          transforms: const [StackEnterTransform()],
          align: (_, _) => Alignment.bottomCenter,
          offset: (_, _) => const Offset(0, -8),
          style: (_, _) => const LabelStyle(
            textStyle: TextStyle(
              color: Colors.black,
              fontSize: 12,
              shadows: [
                Shadow(color: Colors.white, offset: Offset(-1, 0), blurRadius: 2),
                Shadow(color: Colors.white, offset: Offset(1, 0), blurRadius: 2),
                Shadow(color: Colors.white, offset: Offset(0, -1), blurRadius: 2),
                Shadow(color: Colors.white, offset: Offset(0, 1), blurRadius: 2),
              ],
            ),
          ),
          animation: const AnimationSpec(
            enter: AnimData(animation: FadeInAnimation(), duration: Duration(milliseconds: 300)),
          ),
        ),
      ],
      coord: [
        Cartesian(
          axisStyles: [
            AxisSpec.ofY(
              label: AxisLabel(
                formatter: (value) => const NumberFormatter()
                    .format(value as num?, const FormatHint(pattern: '~s'))
                    .replaceAll('K', 'k'),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
