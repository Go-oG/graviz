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
            xOf((e) => e['genre']),
            yOf((e) => e['sold']),
            styleOf((e) => e['genre']),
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
