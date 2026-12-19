import 'package:examples/src/model/base.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_lottie/graviz_lottie.dart';

import '../../source_code.g.dart';

abstract final class LottieAnimations {
  static ExampleItem lottie() {
    return ExampleItem(
      'Lottie',
      'assets/previews/animation/lottie/lottie.gif',
      sourceCode: exampleSources['animation/lottie/lottie.dart']!,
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
          PointMark<String>(
            encoders: [
              xOf((e) => 'Strategy'),
              yOf((e) => 250),
              ...sizeValue(240),
              shapeValue(LottieShapeSpec.assets(
                  'assets/animations/lottie.json',
                )),
            ],
            dataProvider: ConstDataProvider(['lottie']),
            animation: AnimationSpec.none,
            shapeBuilder: lottieShapeBuilder,
          ),
        ],
      ),
    );
  }
}
