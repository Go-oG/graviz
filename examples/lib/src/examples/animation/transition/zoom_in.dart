import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final zoomInExample = _zoomIn();

ExampleItem _zoomIn() {
  final styles = ChartTheme.light.palette
      .map(
        (color) =>
            PaintStyle(fillColor: color.withValues(alpha: 0.3), strokeColor: color, strokeWidth: 1),
      )
      .toList();
  // G2 的 size 表示半径，宽高通道使用直径
  const sizeScale = ScaleSpec(type: ScaleType.power, base: 0.5, ranges: [8, 130]);
  return ExampleItem(
    "ZoomIn",
    'assets/previews/animation/transition/zoom_in.gif',
    sourceCode: exampleSources['animation/transition/zoom_in.dart']!,
    option: ChartOption(
      marks: [
        PointMark<Map<String, Object?>>(
          encoders: [
            xField('GDP', scale: const ScaleSpec(nice: false)),
            yField('LifeExpectancy', scale: const ScaleSpec(domains: [65, 90], nice: false)),
            styleField('continent', scale: ScaleSpec(ranges: styles)),
            Encoder.of(
              dim: Dim.width,
              fieldName: 'Population',
              accessor: (e, _) => e['Population'],
              scale: sizeScale,
            ),
            Encoder.of(
              dim: Dim.height,
              fieldName: 'Population',
              accessor: (e, _) => e['Population'],
              scale: sizeScale,
            ),
            Encoder.valueOf(dim: Dim.shape, value: ShapeSpec.circle),
          ],
          dataProvider: AssetDataProvider(asset: 'assets/data/alipay/bubble.json'),
          animation: const AnimationSpec(
            enter: AnimData(
              animation: ZoomInAnimation(),
              duration: Duration(milliseconds: 1000),
              threshold: 0,
            ),
          ),
        ),
      ],
      legend: const Legend(type: LegendType.discrete, icon: ShapeSpec.circle),
      padding: const EdgeInsets.only(left: 30),
    ),
  );
}
