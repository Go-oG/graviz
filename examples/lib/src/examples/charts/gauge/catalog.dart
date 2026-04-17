import '../../../model/base.dart';
import 'gauge_custom_color.dart' as e1;
import 'gauge_custom_shape.dart' as e3;
import 'gauge_custom_style.dart' as e4;
import 'gauge_default.dart' as e0;
import 'gauge_round.dart' as e2;

final gaugeGroup = ExampleGroup('仪表盘', [
  e0.gaugeDefaultExample,
  e1.gaugeCustomColorExample,
  e2.gaugeRoundExample,
  e3.gaugeCustomShapeExample,
  e4.gaugeCustomStyleExample,
]);
