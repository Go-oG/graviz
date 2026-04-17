import '../../../model/base.dart';
import 'area.dart' as e2;
import 'area_band.dart' as e15;
import 'area_basic.dart' as e0;
import 'area_difference.dart' as e14;
import 'area_gradient.dart' as e7;
import 'area_percentage.dart' as e6;
import 'area_range.dart' as e16;
import 'area_stacked_basic.dart' as e5;
import 'area_with_negative.dart' as e4;
import 'cascade_area.dart' as e12;
import 'label.dart' as e13;
import 'missing_data_area.dart' as e3;
import 'orderly_area.dart' as e9;
import 'percentage_area.dart' as e11;
import 'population_by_state.dart' as e20;
import 'radial_area.dart' as e21;
import 'range_spline_area.dart' as e17;
import 'rank_trend_area.dart' as e18;
import 'stacked_area.dart' as e8;
import 'step_area.dart' as e1;
import 'streamgraph.dart' as e10;
import 'streamgraph_transitions.dart' as e19;

final areaGroup = ExampleGroup("面积图", [
  e0.areaBasicExample,
  e1.stepAreaExample,
  e2.areaExample,
  e3.missingDataAreaExample,
  e4.areaWithNegativeExample,
  e5.areaStackedBasicExample,
  e6.areaPercentageExample,
  e7.areaGradientExample,
  e8.stackedAreaExample,
  e9.orderlyAreaExample,
  e10.streamgraphExample,
  e19.streamgraphTransitionsExample,
  e20.populationByStateExample,
  e21.radialAreaExample,
  e11.percentageAreaExample,
  e12.cascadeAreaExample,
  e13.labelExample,
  e14.areaDifferenceExample,
  e15.areaBandExample,
  e16.areaRangeExample,
  e17.rangeSplineAreaExample,
  e18.rankTrendAreaExample,
]);
