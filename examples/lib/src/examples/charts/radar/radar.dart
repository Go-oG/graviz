import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final radarExample = ExampleItem(
  '雷达图',
  'assets/previews/charts/radar/radar.png',
  sourceCode: exampleSources['charts/radar/radar.dart']!,
  option: buildRadarScoreChart(RadarScoreStyle.filled),
);
