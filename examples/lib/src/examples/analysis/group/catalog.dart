import '../../../model/base.dart';
import 'bar_aggregated.dart' as e2;
import 'bar_aggregated_normalized_stacked.dart' as e5;
import 'bar_aggregated_normalized_stacked_1d.dart' as e6;
import 'bar_aggregated_with_label.dart' as e3;
import 'bar_aggregated_with_stacked.dart' as e4;
import 'bar_layered.dart' as e0;
import 'bar_multi_measure.dart' as e7;
import 'bar_stacked_diverging.dart' as e1;

final groupGroup = ExampleGroup("分组", [
  e0.barLayeredExample,
  e1.barStackedDivergingExample,
  e2.barAggregatedExample,
  e3.barAggregatedWithLabelExample,
  e4.barAggregatedWithStackedExample,
  e5.barAggregatedNormalizedStackedExample,
  e6.barAggregatedNormalizedStacked1dExample,
  e7.barMultiMeasureExample,
]);
