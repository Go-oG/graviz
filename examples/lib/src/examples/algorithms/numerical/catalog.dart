import '../../../model/base.dart';
import 'monte_carlo.dart' as e0;
import 'newton_method.dart' as e1;

final numericalAlgorithmGroup = ExampleGroup("数值方法", [
  e0.monteCarloExample,
  e1.newtonMethodExample,
]);
