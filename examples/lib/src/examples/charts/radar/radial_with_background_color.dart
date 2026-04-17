import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final radialWithBackgroundColorExample = ExampleItem(
  '雷达图(带底色)',
  'assets/previews/charts/radar/radial_with_background_color.jpg',
  sourceCode: exampleSources['charts/radar/radial_with_background_color.dart']!,
  option: buildRadarScoreChart(RadarScoreStyle.background),
);
