import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final intervalPolarExample = _intervalPolar();

ExampleItem _intervalPolar() {
  return ExampleItem(
    '玫瑰图动画',
    'assets/previews/animation/group/interval_polar.gif',
    sourceCode: exampleSources['animation/group/interval_polar.dart']!,
    option: ChartOption(
      marks: [
        IntervalMark<Map<String, Object?>>(
          encoders: [
            Encoder.of(dim: Dim.x, accessor: (e, _) => e['Month']),
            Encoder.of(
              dim: Dim.y,
              accessor: (e, _) => e['Death'],
              scale: const ScaleSpec(type: ScaleType.power, base: 0.5),
            ),
            Encoder.of(dim: Dim.style, accessor: (e, _) => e['Type']),
          ],
          dataProvider: AssetDataProvider(
            asset: 'assets/data/antv/deaths.json',
          ),
          transforms: const [
            StackMarkTransform(),
            StackEnterTransform(
              groupBy: [Dim.style, Dim.x],
              duration: Duration(milliseconds: 2000),
            ),
          ],
          animation: const AnimationSpec(
            enter: AnimData(
              animation: WaveInAnimation(),
              duration: Duration(milliseconds: 2000),
            ),
          ),
        ),
      ],
      coord: [
        Polar(
          padding: const EdgeInsets.all(30),
          axisStyles: const [
            AxisSpec.ofX(
              tick: AxisTick(
                inside: false,
                tick: MainTick(
                  length: 3,
                  style: PaintStyle.stroke(strokeColor: Color(0xff999999)),
                ),
              ),
              label: AxisLabel(
                inside: false,
                style: LabelStyle(
                  textStyle: TextStyle(
                    color: Color(0xff999999),
                    fontSize: 10,
                    fontFamily: 'NotoSansSC',
                  ),
                ),
              ),
            ),
            AxisSpec.ofY(enable: false),
          ],
        ),
      ],
      legend: Legend(
        icon: ShapeSpec.rect,
        position: Position.top,
        align: Align.start,
        margin: EdgeInsets.fromLTRB(16, 12, 16, 0),
        itemBuilder: DefaultLegendItemBuilder(
          iconSize: Size.square(10),
          itemGap: 6,
          textStyle: (_, _) => const LabelStyle(
            textStyle: TextStyle(
              color: Color(0xff333333),
              fontSize: 12,
              fontFamily: 'NotoSansSC',
            ),
          ),
        ),
      ),
    ),
  );
}
