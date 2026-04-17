import '../../model/base.dart';
import 'classic/catalog.dart' as g1;
import 'graph/catalog.dart' as g2;
import 'numerical/catalog.dart' as g4;
import 'sort/catalog.dart' as g0;
import 'structure/catalog.dart' as g3;

final algorithmCatalog = ExampleCatalog("算法", [
  g0.sortGroup,
  g1.classicAlgorithmGroup,
  g2.graphSearchGroup,
  g3.structureAlgorithmGroup,
  g4.numericalAlgorithmGroup,
]);
