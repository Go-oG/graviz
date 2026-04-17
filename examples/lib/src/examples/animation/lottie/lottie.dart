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
              enter: AnimData(animation: FadeInAnimation(), duration: Duration(milliseconds: 1000)),
              exit: AnimData(animation: FadeOutAnimation(), duration: Duration(milliseconds: 2000)),
            ),
          ),
          PointMark<String>(
            encoders: [
              Encoder.of(dim: Dim.x, accessor: (e, _) => 'Strategy'),
              Encoder.of(dim: Dim.y, accessor: (e, _) => 250),
              Encoder.valueOf(dim: Dim.width, value: 240),
              Encoder.valueOf(dim: Dim.height, value: 240),
              Encoder.valueOf(
                dim: Dim.shape,
                value: LottieShapeSpec.assets(
                  'assets/animations/lottie.json',
                ),
              ),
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
