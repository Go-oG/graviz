import '../../../model/base.dart';
import 'exponential.dart' as e2;
import 'linear.dart' as e0;
import 'logarithmic.dart' as e3;
import 'polynomial.dart' as e4;
import 'quadratic.dart' as e1;

final regressionGroup = ExampleGroup("回归线", [
  e0.linearExample,
  e1.quadraticExample,
  e2.exponentialExample,
  e3.logarithmicExample,
  e4.polynomialExample,
]);
