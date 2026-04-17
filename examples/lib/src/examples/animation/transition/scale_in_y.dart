import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final scaleInYExample = _scaleInY();

ExampleItem _scaleInY() {
  return ExampleItem(
    "ScaleInY",
    'assets/previews/animation/transition/scale_in_y.gif',
    sourceCode: exampleSources['animation/transition/scale_in_y.dart']!,
    option: ChartOption(
      marks: [
        IntervalMark<Map<String, Object>>(
          encoders: [
            Encoder.of(dim: Dim.x, accessor: (e, _) => e['genre']),
            Encoder.of(dim: Dim.y, accessor: (e, _) => e['sold']),
            Encoder.of(dim: Dim.style, accessor: (e, _) => e['genre']),
          ],
          dataProvider: ConstDataProvider([
            {'genre': 'Sports', 'sold': 275},
            {'genre': 'Strategy', 'sold': 115},
            {'genre': 'Action', 'sold': 120},
            {'genre': 'Shooter', 'sold': 350},
            {'genre': 'Other', 'sold': 150},
          ]),
          animation: const AnimationSpec(
            enter: AnimData(animation: ScaleInYAnimation(), duration: Duration(milliseconds: 1000)),
            exit: AnimData(animation: ScaleOutYAnimation(), duration: Duration(milliseconds: 2000)),
          ),
        ),
      ],
    ),
  );
}
