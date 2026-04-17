import '../../../model/base.dart';
import 'bar.dart';
import 'bar_basic.dart';
import 'bar_basic_grouped.dart';
import 'bar_basic_grouped_focus.dart';
import 'bar_basic_stacked.dart';
import 'bar_basic_transposed.dart';
import 'bar_diverging.dart';
import 'bar_dodged.dart';
import 'bar_fixed_cornered.dart';
import 'bar_flex.dart';
import 'bar_log.dart';
import 'bar_marimekko.dart';
import 'bar_normalized_stacked.dart';
import 'bar_race.dart';
import 'bar_range.dart';
import 'bar_range_micro.dart';
import 'bar_stacked.dart';
import 'bar_stacked_diverging_rounded.dart';
import 'bar_stacked_horizontal.dart';
import 'bar_var_width.dart';
import 'column_interactive.dart';
import 'column_log.dart';
import 'column_maxwidth.dart';
import 'column_min_height.dart';
import 'revenue_by_format.dart';
import 'interval_style.dart';

final intervalGroup = ExampleGroup("条形图", [
  barBasicExample,
  barBasicTransposedExample,
  barBasicStackedExample,
  barBasicGroupedExample,
  barRaceExample,
  barLogExample,
  columnInteractiveExample,
  columnMaxwidthExample,
  columnMinHeightExample,
  intervalStyleExample,
  columnLogExample,
  barExample,
  barDivergingExample,
  barRangeExample,
  barRangeMicroExample,
  barStackedExample,
  barStackedHorizontalExample,
  barNormalizedStackedExample,
  barDodgedExample,
  barFlexExample,
  barVarWidthExample,
  barMarimekkoExample,
  barFixedCorneredExample,
  barStackedDivergingRoundedExample,
  barBasicGroupedFocusExample,
  revenueByFormatExample,
]);
