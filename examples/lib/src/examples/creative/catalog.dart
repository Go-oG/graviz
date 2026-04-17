import '../../model/base.dart';
import 'charts/epicyclic_gearing.dart';
import 'charts/polar_clock.dart';
import 'math/catalog.dart';

final interestingCatalog = ExampleCatalog("趣味图表", [_interestingGroup, mathsGroup]);

final _interestingGroup = ExampleGroup("趣味可视化", [
  polarClockExample,
  epicyclicGearingExample,
]);
