import '../../model/base.dart';
import 'flow/catalog.dart';
import 'network/catalog.dart';
import 'packing/catalog.dart';
import 'sunburst/catalog.dart';
import 'treemap/catalog.dart';
import 'tree/catalog.dart';

final relationshipCatalog = ExampleCatalog('关系与层次', [
  networkGroup,
  flowGroup,
  treeLayoutGroup,
  treemapLayoutGroup,
  packingGroup,
  sunburstGroup,
]);
