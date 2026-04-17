import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final gridRadialExample = ExampleItem(
  '雷达图(带网格)',
  'assets/previews/charts/radar/grid_radial.jpg',
  sourceCode: exampleSources['charts/radar/grid_radial.dart']!,
  option: buildRadarScoreChart(RadarScoreStyle.grid),
);
