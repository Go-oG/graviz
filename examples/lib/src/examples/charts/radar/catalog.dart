import '../../../model/base.dart';
import 'area_radial.dart' as e6;
import 'complex_radial.dart' as e4;
import 'grid_radial.dart' as e2;
import 'multi_radar.dart' as e1;
import 'parallel_radar.dart' as e5;
import 'radar.dart' as e0;
import 'radial_with_background_color.dart' as e3;
import 'square_radar.dart' as e7;

final radarGroup = ExampleGroup("雷达图", [
  e0.radarExample,
  e1.multiRadarExample,
  e2.gridRadialExample,
  e3.radialWithBackgroundColorExample,
  e4.complexRadialExample,
  e5.parallelRadarExample,
  e6.areaRadialExample,
  e7.squareRadarExample,
]);
