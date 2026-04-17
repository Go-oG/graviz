import '../../../model/base.dart';
import 'point_aggregated.dart' as e10;
import 'point_basic.dart' as e0;
import 'point_bubble.dart' as e8;
import 'point_category_color.dart';
import 'point_dot.dart' as e11;
import 'point_jitter.dart' as e6;
import 'point_jitter_radial.dart';
import 'point_label.dart' as e3;
import 'point_log.dart' as e9;
import 'point_matrix.dart' as e13;
import 'point_one_dimension.dart' as e1;
import 'point_sequential.dart' as e5;
import 'point_shape.dart' as e4;
import 'point_stacked.dart' as e7;
import 'point_strip.dart' as e2;
import 'point_style.dart' as e12;

final pointGroup = ExampleGroup("散点图", [
  e0.pointBasicExample,
  e1.pointOneDimensionExample,
  e2.pointStripExample,
  e3.pointLabelExample,
  e4.pointShapeExample,
  e5.pointSequentialExample,
  e6.pointJitterExample,
  pointJitterRadialExample,
  e7.pointStackedExample,
  e8.pointBubbleExample,
  e9.pointLogExample,
  e10.pointAggregatedExample,
  e11.pointDotExample,
  e12.pointStyleExample,
  pointCategoryColorExample,
  e13.pointMatrixExample,
]);
