import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final pathInExample = _pathIn();

ExampleItem _pathIn() {
  return ExampleItem(
    "PathIn",
    'assets/previews/animation/transition/path_in.gif',
    sourceCode: exampleSources['animation/transition/path_in.dart']!,
    option: ChartOption(
      marks: [
        LineMark<Map<String, Object?>>(
          encoders: [xField('date'), yField('close')],
          dataProvider: AssetDataProvider(
            asset: 'assets/data/alipay/551d80c6-a6be-4f3c-a82a-abd739e12977.csv',
          ),
          animation: const AnimationSpec(
            enter: AnimData(
              animation: PathGrowAnimation(),
              duration: Duration(milliseconds: 1000),
              // 整条折线共用一个动画，不按数据点数量禁用入场动画
              threshold: 0,
            ),
          ),
        ),
      ],
    ),
  );
}
