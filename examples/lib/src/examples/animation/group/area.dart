import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final areaExample = _area();

ExampleItem _area() {
  return ExampleItem(
    '面积图动画',
    'assets/previews/animation/group/area.gif',
    sourceCode: exampleSources['animation/group/area.dart']!,
    option: ChartOption(
      marks: [
        AreaMark<Map<String, Object?>>(
          encoders: [
            Encoder.of(dim: Dim.x, accessor: (e, _) => e['Year']),
            Encoder.of(
              dim: Dim.y,
              accessor: (e, _) => e['Share'],
              scale: const ScaleSpec(nice: false),
            ),
            Encoder.of(dim: Dim.style, accessor: (e, _) => e['OperatingSystem']),
            Encoder.of(dim: Dim.series, accessor: (e, _) => e['OperatingSystem']),
          ],
          dataProvider: AssetDataProvider(asset: 'assets/data/antv/os.json'),
          transforms: const [
            StackEnterTransform(groupBy: [Dim.style], duration: Duration(milliseconds: 5000)),
            StackMarkTransform(sorter: OrderTypeSorter(OrderType.value)),
          ],
          lineStyle: const MonotoneXCurve(smooth: 1),
          animation: const AnimationSpec(
            enter: AnimData(animation: GrowInXAnimation(), threshold: -1),
          ),
        ),
      ],
    ),
  );
}
