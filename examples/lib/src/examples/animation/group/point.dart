import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final pointExample = _point();

ExampleItem _point() {
  return ExampleItem(
    '点图动画',
    'assets/previews/animation/group/point.gif',
    sourceCode: exampleSources['animation/group/point.dart']!,
    option: ChartOption(
      marks: [
        PointMark<Map<String, Object?>>(
          encoders: [
            Encoder.of(dim: Dim.x, accessor: (e, _) => e['x'], scale: const ScaleSpec(nice: false)),
            Encoder.of(
              dim: Dim.y,
              accessor: (e, _) => e['y'],
              // 原始数据使用屏幕坐标，Y 值越大位置越靠下
              scale: const ScaleSpec(ranges: [1, 0], nice: false),
            ),
            Encoder.of(
              dim: Dim.style,
              accessor: (e, _) => e['Polio Cases'],
              scale: ScaleSpec(
                type: ScaleType.power,
                base: 0.5,
                ranges: [
                  const HSLColor.fromAHSL(1, 152, 0.8, 0.8).toColor(),
                  const HSLColor.fromAHSL(1, 228, 0.3, 0.4).toColor(),
                ],
                colorInterpolator: const HclInterpolator(),
              ),
            ),
            Encoder.valueOf(dim: Dim.shape, value: ShapeSpec.circle),
          ],
          dataProvider: AssetDataProvider(asset: 'assets/data/antv/polio.json'),
          transforms: const [
            StackEnterTransform(
              groupBy: [Dim.x, Dim.y],
              order: FieldMarkSorter([Dim.style]),
              duration: Duration(milliseconds: 2000),
            ),
          ],
          animation: const AnimationSpec(
            enter: AnimData(animation: FadeInAnimation(), threshold: -1),
          ),
        ),
        TextMark.of(
          x: const Num.percent(0.5),
          y: const Num.percent(0.5),
          text: 'Polio incidence rates',
          align: Alignment.center,
          style: const LabelStyle(textStyle: TextStyle(color: Color(0xff666666), fontSize: 24)),
          animation: const AnimationSpec(
            enter: AnimData(animation: FadeInAnimation(), delay: Duration(milliseconds: 2000)),
          ),
        ),
        TextMark.of(
          x: const Num.percent(0.5),
          y: const Num.percent(0.5),
          text: 'United States, 1950s',
          align: Alignment.center,
          offset: const Offset(0, 30),
          style: const LabelStyle(textStyle: TextStyle(color: Color(0xff666666), fontSize: 18)),
          animation: const AnimationSpec(
            enter: AnimData(animation: FadeInAnimation(), delay: Duration(milliseconds: 2400)),
          ),
        ),
      ],
      coord: [
        Cartesian(
          padding: EdgeInsets.zero,
          axisStyles: const [AxisSpec.ofX(enable: false), AxisSpec.ofY(enable: false)],
        ),
      ],
      legend: const Legend(show: false),
      theme: ChartTheme.dark.copyWith(background: Colors.black, plotBackground: Colors.black),
    ),
  );
}
