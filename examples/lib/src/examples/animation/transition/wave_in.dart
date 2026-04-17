import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final waveInExample = _waveIn();

ExampleItem _waveIn() {
  return ExampleItem(
    "WaveIn",
    'assets/previews/animation/transition/wave_in.gif',
    sourceCode: exampleSources['animation/transition/wave_in.dart']!,
    option: ChartOption(
      marks: [
        IntervalMark<Map<String, Object>>(
          encoders: [
            // 角度范围严格使用堆叠总量，避免刻度取整后饼图留下缺口
            yField('sold', scale: const ScaleSpec(nice: false)),
            styleField('genre'),
          ],
          dataProvider: ConstDataProvider([
            {'genre': 'Sports', 'sold': 275},
            {'genre': 'Strategy', 'sold': 115},
            {'genre': 'Action', 'sold': 120},
            {'genre': 'Shooter', 'sold': 350},
            {'genre': 'Other', 'sold': 150},
          ]),
          transforms: const [StackMarkTransform()],
          animation: const AnimationSpec(
            enter: AnimData(animation: WaveInAnimation(), duration: Duration(milliseconds: 1000)),
          ),
        ),
      ],
      coord: [Theta()],
    ),
  );
}
