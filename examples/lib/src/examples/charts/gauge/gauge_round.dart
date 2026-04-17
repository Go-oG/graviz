import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'gauge_custom_color.dart' show gaugeScoreBands;
import 'shared.dart';

final gaugeRoundExample = ExampleItem(
  '仪表盘内置 round 形状',
  'assets/previews/charts/gauge/gauge_round.jpg',
  sourceCode: exampleSources['charts/gauge/gauge_round.dart']!,
  option: coloredGaugeOption(value: 159, bands: gaugeScoreBands, rounded: true),
);
