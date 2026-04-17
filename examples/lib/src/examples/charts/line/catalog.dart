import '../../../model/base.dart';
import 'base.dart' as e0;
import 'curved.dart' as e1;
import 'line_aggregated_label.dart' as e9;
import 'line_area_clip_path.dart' as e17;
import 'line_basic.dart' as e4;
import 'line_connect_nulls.dart' as e6;
import 'line_gradient_encoding.dart' as e14;
import 'line_normalized.dart' as e8;
import 'line_sample.dart' as e5;
import 'line_series.dart' as e7;
import 'line_series_var_color.dart' as e15;
import 'line_slope.dart' as e18;
import 'line_style.dart' as e19;
import 'line_threshold.dart' as e16;
import 'line_variable_color.dart' as e13;
import 'line_var_size.dart' as e10;
import 'line_var_size_missing.dart' as e11;
import 'line_var_size_facet.dart' as e12;
import 'line_zero_values.dart' as e3;
import 'step.dart' as e2;
import 'train_schedule.dart';

final lineGroup = ExampleGroup("折线图", [
  e0.baseExample,
  e1.curvedExample,
  e2.stepExample,
  e3.lineZeroValuesExample,
  e4.lineBasicExample,
  e5.lineSampleExample,
  e6.lineConnectNullsExample,
  e7.lineSeriesExample,
  trainScheduleExample,
  e8.lineNormalizedExample,
  e9.lineAggregatedLabelExample,
  e10.lineVarSizeExample,
  e11.lineVarSizeMissingExample,
  e12.lineVarSizeFacetExample,
  e13.lineVariableColorExample,
  e14.lineGradientEncodingExample,
  e15.lineSeriesVarColorExample,
  e16.lineThresholdExample,
  e17.lineAreaClipPathExample,
  e18.lineSlopeExample,
  e19.lineStyleExample,
]);
