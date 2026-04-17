import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final intervalExample = _interval();

ExampleItem _interval() {
  return ExampleItem(
    '柱形图动画',
    'assets/previews/animation/group/interval.gif',
    sourceCode: exampleSources['animation/group/interval.dart']!,
    option: ChartOption(
      marks: [
        IntervalMark<Map<String, Object>>(
          encoders: [
            Encoder.of(dim: Dim.x, accessor: (e, _) => e['year']),
            Encoder.of(dim: Dim.y, accessor: (e, _) => e['value']),
            Encoder.of(dim: Dim.style, accessor: (e, _) => e['type']),
          ],
          dataProvider: ConstDataProvider([
            {'type': 'Apple', 'year': '2001', 'value': 260},
            {'type': 'Orange', 'year': '2001', 'value': 100},
            {'type': 'Banana', 'year': '2001', 'value': 90},
            {'type': 'Apple', 'year': '2002', 'value': 210},
            {'type': 'Orange', 'year': '2002', 'value': 150},
            {'type': 'Banana', 'year': '2002', 'value': 30},
          ]),
          transforms: const [
            StackEnterTransform(groupBy: [Dim.style]),
            DodgeTransform(),
          ],
          animation: const AnimationSpec(
            enter: AnimData(animation: ScaleInYAnimation(), duration: Duration(milliseconds: 500)),
          ),
        ),
      ],
    ),
  );
}
