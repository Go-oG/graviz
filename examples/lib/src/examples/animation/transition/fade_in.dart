import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final fadeInExample = _fadeIn();

ExampleItem _fadeIn() {
  return ExampleItem(
    "FadeIn",
    'assets/previews/animation/transition/fade_in.gif',
    sourceCode: exampleSources['animation/transition/fade_in.dart']!,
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
            enter: AnimData(animation: FadeInAnimation(), duration: Duration(milliseconds: 1000)),
            exit: AnimData(animation: FadeOutAnimation(), duration: Duration(milliseconds: 2000)),
          ),
        ),
      ],
    ),
  );
}
