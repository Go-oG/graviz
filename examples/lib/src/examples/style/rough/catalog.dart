import '../../../model/base.dart';
import 'interval.dart' as e2;
import 'line.dart' as e0;
import 'point.dart' as e1;
import 'radial.dart' as e3;

final roughGroup = ExampleGroup("手绘", [
  e0.lineExample,
  e1.pointExample,
  e2.intervalExample,
  e3.radialExample,
]);
