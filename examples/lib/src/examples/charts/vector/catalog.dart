import '../../../model/base.dart';
import 'poisson.dart' as e1;
import 'wind.dart' as e0;

final vectorGroup = ExampleGroup("向量场", [e0.windExample, e1.poissonExample]);
