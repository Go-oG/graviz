import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final scaleInXExample = _scaleInX();

ExampleItem _scaleInX() {
  return ExampleItem(
    "ScaleInX",
    'assets/previews/animation/transition/scale_in_x.gif',
    sourceCode: exampleSources['animation/transition/scale_in_x.dart']!,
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
            enter: AnimData(animation: ScaleInXAnimation(), duration: Duration(milliseconds: 1000)),
            exit: AnimData(animation: ScaleOutXAnimation(), duration: Duration(milliseconds: 2000)),
          ),
        ),
      ],
    ),
  );
}
