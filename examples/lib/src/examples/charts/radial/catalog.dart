import '../../../model/base.dart';
import 'apple_activity.dart' as e2;
import 'bar_cornered_radial.dart' as e1;
import 'bar_radial.dart' as e0;
import 'radial_bar_with_background.dart' as e3;
import 'radial_line.dart' as e5;
import 'radial_stacked.dart' as e4;

final radialGroup = ExampleGroup("径向图", [
  e0.barRadialExample,
  e1.barCorneredRadialExample,
  e2.appleActivityExample,
  e3.radialBarWithBackgroundExample,
  e4.radialStackedExample,
  e5.radialLineExample,
]);
